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
        var processedSig, intensity, cutoff, filtered, wet, steps, sampleRate, crushed, bassBoost, reverb, delayTime, delayed;
        
        // Use buffer number as iteration count for cumulative degradation
        var iteration = outBuf - 1; // Buffer 1 = iteration 0, Buffer 2 = iteration 1, etc.
        var degradation = (iteration * 0.12).clip(0, 1); // Slower degradation - 12% each iteration
        
        // Apply cumulative degradation that gets worse over time
        processedSig = if(entityID == 0, {
            // Entity 0: Progressive muffling + bass boost + reverb
            cutoff = LinExp.kr(degradation, 0, 1, 20000, 300); // Increasingly muffled
            filtered = LPF.ar(sig, cutoff);
            // Add bass boost that increases with degradation
            bassBoost = BPF.ar(filtered, 120, 0.5) * (degradation * 2); // Bass around 120Hz
            filtered = filtered + bassBoost;
            // Add reverb that increases with degradation
            wet = degradation * 0.4; // Max 40% reverb
            reverb = FreeVerb.ar(filtered, wet, 0.8, 0.3); // Room reverb
            filtered + reverb; // Mix dry and reverb
        }, {
            // Entity 1: Progressive low-pass + delay + bass emphasis
            cutoff = LinExp.kr(degradation, 0, 1, 20000, 400); // Muffled but not as extreme
            filtered = LPF.ar(sig, cutoff);
            // Emphasize low-mids for warmth
            bassBoost = BPF.ar(filtered, 200, 0.7) * (degradation * 1.5); // Low-mid boost
            filtered = filtered + bassBoost;
            // Add delay that increases with degradation
            delayTime = LinExp.kr(degradation, 0, 1, 0.01, 0.15); // 10ms to 150ms delay
            wet = degradation * 0.3; // Max 30% delay
            delayed = DelayC.ar(filtered, 0.2, delayTime);
            filtered + (delayed * wet); // Mix dry and delay
        });
        
        // Output processed audio
        Out.ar(0, processedSig * amp);
        // RECORD processed audio into assigned output buffer
        RecordBuf.ar(processedSig, outBuf, 0, 1, 0, 1, 0, 1);
        // Send callback with entityID, output buffer ID, numFrames, and numChannels
        SendReply.kr(Trig1.kr(finished >= 0.99, 0.01), '/entity_done', [entityID, outBuf, BufFrames.kr(outBuf), BufChannels.kr(outBuf)]);
        // Synth frees itself via doneAction: 2
    }).add;
    
    "SynthDefs loaded.".postln;
}; 