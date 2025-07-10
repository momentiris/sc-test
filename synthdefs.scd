// SynthDef definitions for Sound Conversation System

// SynthDef setup function
~setupSynthDefs = {
    "Loading SynthDefs...".postln;
    
    // Play file once
    SynthDef(\playFile, {
        arg buf, out=0, amp=0.7;
        var sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2);
        Out.ar(out, sig * amp);
    }).add;

    // Entity A processor - duration-based single callback
    SynthDef(\entityA, {
        arg inBuf, outBuf, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 2);
        var duration = BufDur.kr(inBuf);
        var finished = Line.kr(0, 1, duration, doneAction: 0);
        // For now, just pass through - later we can add effects here  
        Out.ar(0, sig * amp);
        // RECORD processed audio into assigned output buffer
        RecordBuf.ar(sig, outBuf, 0, 1, 0, 1, 0, 1);
        // Send callback with OUTPUT buffer ID, numFrames, and numChannels
        SendReply.kr(Trig1.kr(finished >= 0.99, 0.01), '/entityA_done', [outBuf, BufFrames.kr(outBuf), BufChannels.kr(outBuf)]);
        // Debug: send a message immediately when synth starts
        SendReply.kr(Impulse.kr(0), '/entityA_started', [outBuf]);
        // Synth frees itself via doneAction: 2
    }).add;

    // Entity B processor - duration-based single callback
    SynthDef(\entityB, {
        arg inBuf, outBuf, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 2);
        var duration = BufDur.kr(inBuf);
        var finished = Line.kr(0, 1, duration, doneAction: 0);
        // For now, just pass through - later we can add effects here
        Out.ar(0, sig * amp);
        // RECORD processed audio into assigned output buffer
        RecordBuf.ar(sig, outBuf, 0, 1, 0, 1, 0, 1);
        // Send callback with OUTPUT buffer ID, numFrames, and numChannels
        SendReply.kr(Trig1.kr(finished >= 0.99, 0.01), '/entityB_done', [outBuf, BufFrames.kr(outBuf), BufChannels.kr(outBuf)]);
        // Debug: send a message immediately when synth starts
        SendReply.kr(Impulse.kr(0), '/entityB_started', [outBuf]);
        // Synth frees itself via doneAction: 2
    }).add;
    
    "SynthDefs loaded.".postln;
}; 