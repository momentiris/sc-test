// Simple sound looper with callback structure

// Main initialization callback
~initSoundLooper = {
    "Server booted! Loading buffers...".postln;
    
    // Load buffers
    ~sourceBuffer = Buffer.read(s, "sitcom_laugh.wav".resolveRelative);
    ~recordBuffer = Buffer.alloc(s, 441000, 2);

    // Check if buffer loaded
    fork {
        2.wait; // Wait for buffer to load
        "Source buffer info:".postln;
        ~sourceBuffer.numChannels.postln;
        ~sourceBuffer.numFrames.postln;
        ~sourceBuffer.sampleRate.postln;
    };

    // Define SynthDefs
    ~setupSynthDefs.value;
    
    // Define control functions
    ~setupControlFunctions.value;
    
    "Simple sound looper ready!".postln;
    "Commands:".postln;
    "  ~startLoop.value - Start looping immediately".postln;
    "  ~play.value      - Play once".postln;
    "  ~stop.value      - Stop all sounds".postln;
    "  ~testBeep.value  - Test audio".postln;
};

// SynthDef setup function
~setupSynthDefs = {
    SynthDef(\playFile, {
        arg buf, out=0, amp=0.7;
        var sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2);
        Out.ar(out, sig * amp);
    }).add;

    SynthDef(\looper, {
        arg buf, out=0, amp=0.5;
        var sig = PlayBuf.ar(2, buf, loop: 1);
        Out.ar(out, sig * amp);
    }).add;
    
    "SynthDefs loaded.".postln;
};

// Control functions setup
~setupControlFunctions = {
    // Test beep function
    ~testBeep = {
        "Testing beep...".postln;
        {SinOsc.ar(440, 0, 0.3) * EnvGen.kr(Env.perc, doneAction: 2)}.play;
    };

    // Play function
    ~play = {
        "Starting playback...".postln;
        ~synth = Synth(\playFile, [\buf, ~sourceBuffer]);
        "Synth created:".postln;
        ~synth.postln;
    };

    // Start loop function
    ~startLoop = {
        "Starting loop...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Copy the source buffer to record buffer immediately
        ~sourceBuffer.copyData(~recordBuffer);
        "Buffer copied, starting loop...".postln;
        
        // Start the loop
        ~loop = Synth(\looper, [\buf, ~recordBuffer]);
        "Loop synth created:".postln;
        ~loop.postln;
    };

    // Stop function
    ~stop = {
        "Stopping all synths...".postln;
        // First try to free known synths gracefully
        [~synth, ~loop].do { |synth|
            if(synth.notNil) {
                try {
                    synth.free;
                    ("Freed: " ++ synth).postln;
                } {
                    ("Synth already freed: " ++ synth).postln;
                };
            };
        };
        // Small delay to let individual frees complete
        0.1.wait;
        // Clear references
        ~synth = nil;
        ~loop = nil;
        "All stopped.".postln;
    };
    
    "Control functions loaded.".postln;
    ~startLoop.value;
    // ~stop.value;
};

// Boot server and initialize
s.waitForBoot(~initSoundLooper);
