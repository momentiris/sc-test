// Simple sound looper with callback structure

// Main initialization callback
~initSoundLooper = {
    "Server booted! Loading buffers...".postln;
    
    // Load buffers with completion callback
    ~sourceBuffer = Buffer.read(s, "sitcom_laugh.wav".resolveRelative, action: {
        "Source buffer loaded successfully!".postln;
        "Source buffer info:".postln;
        ~sourceBuffer.numChannels.postln;
        ~sourceBuffer.numFrames.postln;
        ~sourceBuffer.sampleRate.postln;
        
        // Now it's safe to start the conversation
        ~startConversation.value;
    });
    
    ~bufferA = Buffer.alloc(s, 441000, 2);  // Entity A's buffer
    ~bufferB = Buffer.alloc(s, 441000, 2);  // Entity B's buffer
    
    // Conversation state
    ~currentEntity = \A;  // Which entity is currently active
    ~conversationActive = false;

    // Define SynthDefs
    ~setupSynthDefs.value;
    
    // Define control functions
    ~setupControlFunctions.value;
    
    "Sound conversation machine ready!".postln;
    "Commands:".postln;
    "  ~startConversation.value - Start entity conversation".postln;
    "  ~play.value             - Play source once".postln;
    "  ~stop.value             - Stop conversation".postln;
    "  ~testBeep.value         - Test audio".postln;
};

// SynthDef setup function
~setupSynthDefs = {
    // Play file once
    SynthDef(\playFile, {
        arg buf, out=0, amp=0.7;
        var sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2);
        Out.ar(out, sig * amp);
    }).add;

    // Entity A processor - sends callback when done
    SynthDef(\entityA, {
        arg inBuf, outBuf, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), doneAction: 0);
        var done = Done.kr(sig);
        // For now, just pass through - later we can add effects here
        Out.ar(0, sig * amp);
        // Send callback when playback is done
        SendReply.kr(done, '/entityA_done', [1]);  // Add value for debugging
        // Debug: send a message immediately when synth starts
        SendReply.kr(Impulse.kr(0), '/entityA_started', [1]);
        FreeSelf.kr(done);
    }).add;

    // Entity B processor - sends callback when done
    SynthDef(\entityB, {
        arg inBuf, outBuf, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), doneAction: 0);
        var done = Done.kr(sig);
        // For now, just pass through - later we can add effects here
        Out.ar(0, sig * amp);
        // Send callback when playback is done
        SendReply.kr(done, '/entityB_done');
        FreeSelf.kr(done);
    }).add;
    
    "SynthDefs loaded.".postln;
};

// Control functions setup
~setupControlFunctions = {
    // Set up OSC responders for entity callbacks
    ~setupEntityCallbacks.value;
    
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

    // Start conversation between entities
    ~startConversation = {
        "Starting conversation...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Initialize: Entity A gets the source audio
        ~sourceBuffer.copyData(~bufferA);
        "Source copied to Entity A buffer".postln;
        
        ~conversationActive = true;
        ~currentEntity = \A;
        ~nextEntityTurn.value;
    };
    
    // Set up callback responders
    ~setupEntityCallbacks = {
        // Clean up any existing responders
        if(~entityAResponder.notNil) { ~entityAResponder.free };
        if(~entityBResponder.notNil) { ~entityBResponder.free };
        if(~debugResponder.notNil) { ~debugResponder.free };
        
        // Debug responder
        ~debugResponder = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity A started! msg: " ++ msg).postln;
        }, '/entityA_started');
        
        // Entity A done callback
        ~entityAResponder = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity A finished! msg: " ++ msg).postln;
            "Entity A finished, switching to Entity B".postln;
            if(~conversationActive) {
                ~bufferA.copyData(~bufferB);  // Pass audio to Entity B
                ~currentEntity = \B;
                ~nextEntityTurn.value;
            };
        }, '/entityA_done');
        
        // Entity B done callback
        ~entityBResponder = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity B finished! msg: " ++ msg).postln;
            "Entity B finished, switching to Entity A".postln;
            if(~conversationActive) {
                ~bufferB.copyData(~bufferA);  // Pass audio back to Entity A
                ~currentEntity = \A;
                ~nextEntityTurn.value;
            };
        }, '/entityB_done');
        
        "Entity callbacks set up.".postln;
    };
    
    // Handle entity turns (no more timers!)
    ~nextEntityTurn = {
        if(~conversationActive) {
            if(~currentEntity == \A) {
                "Entity A's turn...".postln;
                ~entityA = Synth(\entityA, [\inBuf, ~bufferA]);
                ("Debug: Created Entity A synth: " ++ ~entityA).postln;
            } {
                "Entity B's turn...".postln;
                ~entityB = Synth(\entityB, [\inBuf, ~bufferB]);
                ("Debug: Created Entity B synth: " ++ ~entityB).postln;
            };
        } {
            "Debug: Conversation not active, skipping turn".postln;
        };
    };

    // Stop conversation
    ~stopConversation = {
        "Stopping conversation...".postln;
        ~conversationActive = false;
        
        // Free entity synths gracefully
        [~entityA, ~entityB, ~synth].do { |synth|
            if(synth.notNil) {
                try {
                    synth.free;
                    ("Freed: " ++ synth).postln;
                } {
                    ("Synth already freed: " ++ synth).postln;
                };
            };
        };
        
        // Clean up OSC responders
        if(~entityAResponder.notNil) { ~entityAResponder.free; ~entityAResponder = nil };
        if(~entityBResponder.notNil) { ~entityBResponder.free; ~entityBResponder = nil };
        
        // Small delay to let individual frees complete
        0.1.wait;
        
        // Clear references
        ~entityA = nil;
        ~entityB = nil;
        ~synth = nil;
        ~currentEntity = \A;
        "Conversation stopped.".postln;
    };
    
    // Keep old name for convenience
    ~stop = ~stopConversation;
    
    "Control functions loaded.".postln;
    // Conversation will start automatically when buffer is loaded
    // ~stop.value;
};

// Boot server and initialize
s.waitForBoot(~initSoundLooper);
