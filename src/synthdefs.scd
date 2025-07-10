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

    // Generic entity processor - takes entityID as number (0 for A, 1 for B)
    SynthDef(\entityProcessor, {
        arg inBuf, outBuf, entityID=0, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 2);
        var duration = BufDur.kr(inBuf);
        var finished = Line.kr(0, 1, duration, doneAction: 0);
        // For now, just pass through - later we can add effects here  
        Out.ar(0, sig * amp);
        // RECORD processed audio into assigned output buffer
        RecordBuf.ar(sig, outBuf, 0, 1, 0, 1, 0, 1);
        // Send callback with entityID, output buffer ID, numFrames, and numChannels
        SendReply.kr(Trig1.kr(finished >= 0.99, 0.01), '/entity_done', [entityID, outBuf, BufFrames.kr(outBuf), BufChannels.kr(outBuf)]);
        // Debug: send a message immediately when synth starts
        SendReply.kr(Impulse.kr(0), '/entity_started', [entityID, outBuf]);
        // Synth frees itself via doneAction: 2
    }).add;
    
    "SynthDefs loaded.".postln;
}; 