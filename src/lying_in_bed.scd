~room = (currentIteration: 0, maxIterations: 32, iterationDelay: 1.0, sourceBuffer: nil, buffers: nil);

~setupSynthDefs = {
    SynthDef(\playFile, { arg buf, out=0, amp=0.7; var sig; sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2); Out.ar(out, sig * amp); }).add;
    SynthDef(\roomProcessor, { 
        arg inBuf, outBuf, iteration=0, roomGain=0.7;
        var sig, duration, roomSig, reverb, stretchRate, delay;
        var stretchFactor, accumulationFactor;
        stretchRate = 0.98; // Slight time stretch each iteration
        sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf) * stretchRate, loop: 0, doneAction: 2);
        
        // Simpler duration calculation for now
        duration = BufDur.kr(inBuf) * (1.5 + (iteration * 0.3)); // Start with 1.5x, add 30% per iteration
        
        // Debug: Print duration info
        duration.poll(1, "Duration for iteration " ++ iteration);
        BufDur.kr(inBuf).poll(1, "Original buffer duration");
        
        roomSig = PitchShift.ar(sig, 0.2, 1.0, 0.02, 0.1); // Time stretch without pitch change
        roomSig = (roomSig * 3).tanh * 0.7; // Warm tape-like distortion
        delay = DelayC.ar(roomSig, 0.8, 0.25) * 0.4; // Reduced delay feedback
        roomSig = roomSig + delay + (DelayC.ar(roomSig, 1.2, 0.45) * 0.25); // Reduced second delay
        roomSig = HPF.ar(roomSig, 20); // Remove DC buildup and low rumble
        reverb = FreeVerb.ar(roomSig, 0.5, 0.9, 0.2);
        roomSig = roomSig + (reverb * 0.6);
        roomSig = LPF.ar(roomSig, 12000);
        roomSig = LeakDC.ar(roomSig); // Block DC offset accumulation
        roomSig = Limiter.ar(roomSig, 0.95); // Prevent harsh spikes
        roomSig = roomSig + (PinkNoise.ar(0.002));
        Out.ar(0, roomSig * roomGain);
        RecordBuf.ar(roomSig, outBuf, 0, 1, 0, 1, 0, 1);
        
        // Debug: Monitor completion progress
        Line.kr(0, 1, duration).poll(0.5, "Completion progress");
        
        // Simple timer-based completion
        SendReply.kr(Trig.kr(Line.kr(0, 1, duration), 0.99), '/iteration_complete', [iteration, outBuf]);
    }).add;
};

~initRoomSimulation = {
    if(Server.default.serverRunning.not) { "Boot server first".postln; ^nil };
    Server.default.sync;
    ~setupSynthDefs.value;
    // Much larger buffers to accommodate stretched + delayed + reverbed audio
    ~room.buffers = Array.fill(~room.maxIterations + 1, { Buffer.alloc(Server.default, Server.default.sampleRate * 30, 2) });
    Server.default.sync;
    "Initialized".postln;
};

~loadSourceAudio = { |path|
    if(~room.sourceBuffer.notNil) { ~room.sourceBuffer.free };
    ~room.sourceBuffer = Buffer.read(Server.default, path, action: { |buf|
        buf.copyData(~room.buffers[0]);
        "Audio loaded".postln;
    });
};

~setupOSCResponder = {
    OSCdef(\iterationComplete, { |msg|
        var iteration = msg[3];
        ("OSC received: iteration " ++ iteration ++ " complete").postln;
        if(iteration < ~room.maxIterations) {
            ("Waiting " ++ ~room.iterationDelay ++ "s before next iteration...").postln;
            { ~room.iterationDelay.wait; ~processNextIteration.value; }.fork;
        } { "All iterations complete!".postln; }
    }, '/iteration_complete');
    "OSC responder set up for /iteration_complete".postln;
};

~processNextIteration = {
    ~room.currentIteration = ~room.currentIteration + 1;
    if(~room.currentIteration <= ~room.maxIterations) {
        ("Starting iteration " ++ ~room.currentIteration).postln;
        Synth(\roomProcessor, [\inBuf, ~room.buffers[~room.currentIteration - 1], \outBuf, ~room.buffers[~room.currentIteration], \iteration, ~room.currentIteration]);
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
~cleanup = { OSCdef(\iterationComplete).free; if(~room.sourceBuffer.notNil) { ~room.sourceBuffer.free }; if(~room.buffers.notNil) { ~room.buffers.do(_.free) }; ~room.buffers = nil; };

~initComplete = {
    if(Server.default.serverRunning.not) {
        Server.default.boot;
        Server.default.doWhenBooted({ ~initRoomSimulation.value; ~loadSourceAudio.("/Users/andlundq/dev/sitcomhaha/src/asdf2.wav"); });
    } { ~initRoomSimulation.value; ~loadSourceAudio.("/Users/andlundq/dev/sitcomhaha/src/asdf2.wav"); };
};

"Quick start: ~initComplete.value then ~startRoomSimulation.value".postln;
"Play: ~playIteration.(n)  Export: ~exportIteration.(n, path)  Clean: ~cleanup.value".postln;

~initComplete.value;
~startRoomSimulation.value;
