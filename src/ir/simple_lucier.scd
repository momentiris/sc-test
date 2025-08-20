~room = (currentIteration: 0, maxIterations: 32, iterationDelay: 1.0, sourceBuffer: nil, buffers: nil, irBuffer: nil, irSpectral: nil, fftSize: 4096);

~setupSynthDefs = {
    SynthDef(\playFile, { arg buf, out=0, amp=0.7; var sig; sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2); Out.ar(out, sig * amp); }).add;
    SynthDef(\roomProcessor, { 
        arg inBuf, outBuf, irBuf, iteration=0, roomGain=0.7;
        var sig, duration, roomSig, testIR, localIR;
        
        sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 2);
        duration = BufDur.kr(inBuf);
        
        // Apply convolution with level control using spectral buffer
        roomSig = [
            PartConv.ar(sig[0], ~room.fftSize, irBuf),
            PartConv.ar(sig[1], ~room.fftSize, irBuf)
        ];
        
        // Clean up signal without arbitrary scaling
        roomSig = LeakDC.ar(roomSig); // Remove DC offset
        roomSig = Limiter.ar(roomSig, 0.95); // Just prevent hard clipping
        
        Out.ar(0, roomSig * roomGain);
        RecordBuf.ar(roomSig, outBuf, 0, 1, 0, 1, 0, 1);
        SendReply.kr(Trig1.kr(Line.kr(0, 1, duration) >= 0.99, 0.01), '/iteration_complete', [iteration, outBuf]);
    }).add;
};

~initRoomSimulation = {
    if(Server.default.serverRunning.not) { "Boot server first".postln; ^nil };
    Server.default.sync;
    ~setupSynthDefs.value;
    // Buffers will be allocated in ~loadSourceAudio based on actual audio duration
    
    // Load impulse response and check for issues
    ~room.irBuffer = Buffer.read(Server.default, "/Users/andlundq/dev/sitcomhaha/src/ir/trim3k.wav", action: { |buf|
        "Impulse response loaded".postln;
        ("IR Duration: " ++ buf.duration ++ " seconds").postln;
        ("IR Channels: " ++ buf.numChannels).postln;
        ("IR Frames: " ++ buf.numFrames).postln;
        
        // Check for problematic values in the IR
        ("Server sample rate: " ++ Server.default.sampleRate).postln;
        ("IR sample rate: " ++ buf.sampleRate).postln;
        if(Server.default.sampleRate != buf.sampleRate) {
            "*** SAMPLE RATE MISMATCH - THIS MIGHT CAUSE ISSUES ***".postln;
        };
        
        buf.loadToFloatArray(action: { |array|
            var hasNaN, maxVal, minVal, bufSize;
            
            hasNaN = array.any(_.isNaN);
            maxVal = array.maxItem;
            minVal = array.minItem;
            ("IR has NaN values: " ++ hasNaN).postln;
            ("IR max value: " ++ maxVal).postln;
            ("IR min value: " ++ minVal).postln;
            if(hasNaN) { "*** IR FILE HAS NaN VALUES - THIS WILL BREAK CONVOLUTION ***".postln; };
            
            // Prepare PartConv spectral buffer
            "Preparing PartConv spectral data...".postln;
            bufSize = PartConv.calcBufSize(~room.fftSize, buf);
            ("Spectral buffer size: " ++ bufSize ++ " frames").postln;
            
            ~room.irSpectral = Buffer.alloc(Server.default, bufSize, 1);
            ~room.irSpectral.preparePartConv(buf, ~room.fftSize);
            Server.default.sync;
            "PartConv spectral data prepared".postln;
        });
    });
    
    Server.default.sync;
    "Initialized".postln;
};

~loadSourceAudio = { |path|
    if(~room.sourceBuffer.notNil) { ~room.sourceBuffer.free };
    ~room.sourceBuffer = Buffer.read(Server.default, path, action: { |buf|
        var audioDuration = buf.duration;
        var irDuration = if(~room.irBuffer.notNil) { ~room.irBuffer.duration } { 2.0 };
        var totalDuration = audioDuration + irDuration + 1.0; // Extra 1 sec safety
        
        ("Source audio duration: " ++ audioDuration ++ " seconds").postln;
        ("IR duration: " ++ irDuration ++ " seconds").postln;
        ("Required buffer duration: " ++ totalDuration ++ " seconds").postln;
        
        // Reallocate buffers to fit the full audio + IR tail
        if(~room.buffers.notNil) { ~room.buffers.do(_.free) };
        ~room.buffers = Array.fill(~room.maxIterations + 1, { 
            Buffer.alloc(Server.default, totalDuration * Server.default.sampleRate, 2)
        });
        
        buf.copyData(~room.buffers[0]);
        "Audio loaded with properly sized buffers".postln;
    });
};

~setupOSCResponder = {
    OSCdef(\iterationComplete, { |msg|
        var iteration = msg[3];
        ("Iteration " ++ iteration ++ " done").postln;
        if(iteration < ~room.maxIterations) {
            { ~room.iterationDelay.wait; ~processNextIteration.value; }.fork;
        } { "Complete!".postln; }
    }, '/iteration_complete');
};

~processNextIteration = {
    ~room.currentIteration = ~room.currentIteration + 1;
    if(~room.currentIteration <= ~room.maxIterations) {
        ("Starting iteration " ++ ~room.currentIteration).postln;
        Synth(\roomProcessor, [\inBuf, ~room.buffers[~room.currentIteration - 1], \outBuf, ~room.buffers[~room.currentIteration], \irBuf, ~room.irSpectral.bufnum, \iteration, ~room.currentIteration]);
    };
};

~startRoomSimulation = {
    if(~room.sourceBuffer.isNil) { "Load audio first".postln; } {
        ~room.currentIteration = 0;
        ~setupOSCResponder.value;
        ~processNextIteration.value;
    };
};

~playIteration = { |n| if(n <= ~room.currentIteration) { Synth(\playFile, [\buf, ~room.buffers[n]]) } { "Not ready".postln } };
~exportIteration = { |n, path| if(n <= ~room.currentIteration) { ~room.buffers[n].write(path, "wav", "float") } };
~cleanup = { 
    OSCdef(\iterationComplete).free; 
    if(~room.sourceBuffer.notNil) { ~room.sourceBuffer.free }; 
    if(~room.irBuffer.notNil) { ~room.irBuffer.free }; 
    if(~room.irSpectral.notNil) { ~room.irSpectral.free }; 
    if(~room.buffers.notNil) { ~room.buffers.do(_.free) }; 
    ~room.buffers = nil; 
};

~initComplete = {
    if(Server.default.serverRunning.not) {
        // Set memory size before booting
        Server.default.boot;
        Server.default.doWhenBooted({ ~initRoomSimulation.value; ~loadSourceAudio.("/Users/andlundq/dev/sitcomhaha/src/ir/laughter.wav"); });
    } { ~initRoomSimulation.value; ~loadSourceAudio.("/Users/andlundq/dev/sitcomhaha/src/ir/laughter.wav"); };
};

"Quick start: ~initComplete.value then ~startRoomSimulation.value".postln;
"Play: ~playIteration.(n)  Export: ~exportIteration.(n, path)  Clean: ~cleanup.value".postln;

~initComplete.value;
~startRoomSimulation.value;
