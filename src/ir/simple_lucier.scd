~room = (currentIteration: 0, maxIterations: 32, iterationDelay: 1.0, sourceBuffer: nil, buffers: nil, irBuffer: nil, irSpectral: nil, fftSize: 4096, recordedDurations: nil);

~setupSynthDefs = {
    SynthDef(\playFile, { arg buf, out=0, amp=0.7; var sig; sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2); Out.ar(out, sig * amp); }).add;
    
    // Separate timing synth
    SynthDef(\timer, { |duration, iteration, outBuf|
        var trigger;
        trigger = TDelay.kr(Impulse.kr(0), duration);
        SendReply.kr(trigger, '/iteration_complete', [iteration, outBuf]);
    }).add;
    
    // Copy original audio without convolution
    SynthDef(\copyOriginal, { |inBuf, outBuf|
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 2);
        Out.ar(0, sig * 0.85); // Higher gain for clean audio
        RecordBuf.ar(sig, outBuf, 0, 1, 0, 1, 0, 1); // Record to buffer
    }).add;
    
    SynthDef(\roomProcessor, { 
        arg inBuf, outBuf, irBuf, irDuration, iteration=0, roomGain=0.15;
        var sig, duration, roomSig, totalDuration;
        
        sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 2);
        duration = BufDur.kr(inBuf);
        
        // Calculate total duration including IR tail
        // The convolution output will be input_duration + IR_duration - 1
        totalDuration = duration + irDuration - (1.0/Server.default.sampleRate);
        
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
    }).add;
};

~initRoomSimulation = {
    if(Server.default.serverRunning.not) { "Boot server first".postln; ^nil };
    Server.default.sync;
    ~setupSynthDefs.value;
    // Buffers will be allocated in ~loadSourceAudio based on actual audio duration
    
    // Load impulse response and check for issues
    ~room.irBuffer = Buffer.read(Server.default, "/Users/andlundq/dev/sitcomhaha/src/ir/5-44k.wav", action: { |buf|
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
        var audioDuration, irDuration, maxDuration, iterationDuration, totalDuration;
        
        audioDuration = buf.duration;
        irDuration = if(~room.irBuffer.notNil) { ~room.irBuffer.duration } { 2.0 };
        
        // Calculate the maximum possible duration after all iterations
        // Each iteration adds IR_duration - 1/sampleRate to the previous duration
        maxDuration = audioDuration;
        
        // Calculate duration after each iteration
        for(1, ~room.maxIterations, { |i|
            iterationDuration = maxDuration + irDuration - (1.0/Server.default.sampleRate);
            maxDuration = iterationDuration;
        });
        
        totalDuration = maxDuration + 5.0; // Extra 5 sec safety
        
        ("Source audio duration: " ++ audioDuration ++ " seconds").postln;
        ("IR duration: " ++ irDuration ++ " seconds").postln;
        ("Max duration after " ++ ~room.maxIterations ++ " iterations: " ++ maxDuration ++ " seconds").postln;
        ("Required buffer duration: " ++ totalDuration ++ " seconds").postln;
        
        // Reallocate buffers to fit the maximum possible convolution output
        if(~room.buffers.notNil) { ~room.buffers.do(_.free) };
        ~room.buffers = Array.fill(~room.maxIterations + 1, { 
            Buffer.alloc(Server.default, totalDuration * Server.default.sampleRate, 2)
        });
        
        // Initialize recorded durations array
        ~room.recordedDurations = Array.fill(~room.maxIterations + 1, 0);
        ~room.recordedDurations[0] = audioDuration; // Initial audio duration
        
        buf.copyData(~room.buffers[0]);
        "Audio loaded with properly sized buffers".postln;
    });
};

~setupOSCResponder = {
    // Add a test responder to see if OSC is working at all
    OSCdef(\testResponder, { |msg| "TEST OSC RECEIVED!".postln; }, '/test');
    
    OSCdef(\iterationComplete, { |msg|
        var iteration = msg[3];
        ("OSC received: Iteration " ++ iteration ++ " done").postln;
        ("Current iteration: " ++ ~room.currentIteration).postln;
        ("Max iterations: " ++ ~room.maxIterations).postln;
        if(iteration < ~room.maxIterations) {
            ("Scheduling next iteration after " ++ ~room.iterationDelay ++ " seconds").postln;
            { ~room.iterationDelay.wait; ~processNextIteration.value; }.fork;
        } { "Complete!".postln; }
    }, '/iteration_complete');
    
    // Test the OSC system
    { 1.wait; SendReply.kr(Impulse.kr(0), '/test', []); }.fork;
};

// Add a manual test function
~testOSC = {
    "Testing OSC system...".postln;
    SynthDef(\testOSC, { SendReply.kr(Impulse.kr(0), '/test', []); }).add;
    Server.default.sync;
    Synth(\testOSC);
};

// Manual trigger for testing
~manualTrigger = {
    "Manual trigger test".postln;
    SendReply.kr(Impulse.kr(0), '/iteration_complete', [1, 0]);
};

~processNextIteration = {
    ~room.currentIteration = ~room.currentIteration + 1;
    if(~room.currentIteration <= ~room.maxIterations) {
        var inputDuration, totalDuration;
        
        ("Starting iteration " ++ ~room.currentIteration).postln;
        ("Input buffer: " ++ ~room.buffers[~room.currentIteration - 1].bufnum).postln;
        ("Output buffer: " ++ ~room.buffers[~room.currentIteration].bufnum).postln;
        ("IR spectral buffer: " ++ ~room.irSpectral.bufnum).postln;
        ("IR duration: " ++ ~room.irBuffer.duration).postln;
        
        // Calculate duration on client side
        if(~room.currentIteration == 1) {
            // For iteration 1, use source audio duration
            if(~room.sourceBuffer.isNil) {
                "ERROR: Source buffer not loaded!".postln;
                ^nil;
            };
            inputDuration = ~room.sourceBuffer.duration;
            totalDuration = inputDuration; // No convolution added for iteration 1
        } {
            // For subsequent iterations, use the recorded duration from previous iteration
            inputDuration = ~room.recordedDurations[~room.currentIteration - 1];
            totalDuration = inputDuration + ~room.irBuffer.duration - (1.0/Server.default.sampleRate);
        };
        
        // Store the calculated duration for the next iteration
        ~room.recordedDurations[~room.currentIteration] = totalDuration;
        
        ("Input duration: " ++ inputDuration ++ " seconds").postln;
        ("Calculated total duration: " ++ totalDuration ++ " seconds").postln;
        ("Buffer capacity: " ++ ~room.buffers[~room.currentIteration].duration ++ " seconds").postln;
        
        if(totalDuration > ~room.buffers[~room.currentIteration].duration) {
            "*** WARNING: Calculated duration exceeds buffer capacity! ***".postln;
        };
        
        if(~room.currentIteration == 1) {
            // Iteration 1: Just copy the original audio without convolution
            ("Iteration 1: Copying original audio without convolution").postln;
            Synth(\copyOriginal, [\inBuf, ~room.sourceBuffer, \outBuf, ~room.buffers[~room.currentIteration]]);
        } {
            // Iteration 2+: Add convolution to previous iteration
            ("Iteration " ++ ~room.currentIteration ++ ": Adding convolution").postln;
            Synth(\roomProcessor, [\inBuf, ~room.buffers[~room.currentIteration - 1], \outBuf, ~room.buffers[~room.currentIteration], \irBuf, ~room.irSpectral.bufnum, \irDuration, ~room.irBuffer.duration, \iteration, ~room.currentIteration]);
        };
        
        ("Synth created for iteration " ++ ~room.currentIteration).postln;
        
        // Start timer separately with calculated duration
        Synth(\timer, [\duration, totalDuration, \iteration, ~room.currentIteration, \outBuf, ~room.buffers[~room.currentIteration].bufnum]);
        ("Timer created for iteration " ++ ~room.currentIteration).postln;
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

// Check current status
~status = {
    ("Current iteration: " ++ ~room.currentIteration ++ " / " ++ ~room.maxIterations).postln;
    if(~room.currentIteration > 0) {
        ("Latest iteration duration: " ++ ~room.recordedDurations[~room.currentIteration] ++ " seconds").postln;
    };
    ("Server memory: " ++ Server.default.options.memSize).postln;
};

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
        Server.default.options.memSize = 32768; // Increase memory size
        Server.default.options.blockSize = 512;
        Server.default.boot;
        Server.default.doWhenBooted({ 
            ~initRoomSimulation.value; 
            ~loadSourceAudio.("/Users/andlundq/dev/sitcomhaha/src/ir/laughter.wav");
        });
    } { 
        ~initRoomSimulation.value; 
        ~loadSourceAudio.("/Users/andlundq/dev/sitcomhaha/src/ir/laughter.wav");
    };
};

"Quick start: ~initComplete.value then ~startRoomSimulation.value".postln;
"Play: ~playIteration.(n)  Export: ~exportIteration.(n, path)  Status: ~status.value  Clean: ~cleanup.value".postln;

~initComplete.value;
~startRoomSimulation.value;
// Remove the automatic start - let user start manually after audio is loaded
