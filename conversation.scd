// Conversation logic for Sound Conversation System

// Only track the manual synth for ~play function
~synth = nil;

// OSC callback responders
~entityAResponder = nil;
~entityBResponder = nil;
~debugResponderA = nil;
~debugResponderB = nil;

// Entity starting functions
~startEntityA = {
    "Entity A's turn...".postln;
    ("Debug: Entity A using bufferB as input, bufferA as output").postln;
    Synth(\entityA, [\inBuf, ~bufferB, \outBuf, ~bufferA]);
    "Entity A synth created".postln;
};

~startEntityB = {
    "Entity B's turn...".postln;
    ("Debug: Entity B using bufferA as input, bufferB as output").postln;
    Synth(\entityB, [\inBuf, ~bufferA, \outBuf, ~bufferB]);
    "Entity B synth created".postln;
};

// Set up callback responders ONCE during initialization
~setupEntityCallbacks = {
    "Setting up OSC callbacks...".postln;
    
    // Clean up any existing responders thoroughly
    [~entityAResponder, ~entityBResponder, ~debugResponderA, ~debugResponderB].do { |responder|
        if(responder.notNil) { 
            responder.free; 
            ("Freed existing responder: " ++ responder).postln;
        };
    };
    
    // Clear references
    ~entityAResponder = nil;
    ~entityBResponder = nil;
    ~debugResponderA = nil;
    ~debugResponderB = nil;
    
    "All existing responders cleaned up.".postln;
    
    // Create new responders
    ~debugResponderA = OSCFunc({ |msg, time, addr, recvPort|
        ("Debug: Entity A started! msg: " ++ msg).postln;
    }, '/entityA_started');
    
    ~debugResponderB = OSCFunc({ |msg, time, addr, recvPort|
        ("Debug: Entity B started! msg: " ++ msg).postln;
    }, '/entityB_started');
    
    // Entity A done → directly call Entity B
    ~entityAResponder = OSCFunc({ |msg, time, addr, recvPort|
        ("Entity A finished! msg: " ++ msg).postln;
        fork {
            0.1.wait; // Brief delay for cleanup
            "Entity A → Entity B".postln;
            ~startEntityB.value;
        };
    }, '/entityA_done');
    
    // Entity B done → directly call Entity A
    ~entityBResponder = OSCFunc({ |msg, time, addr, recvPort|
        ("Entity B finished! msg: " ++ msg).postln;
        fork {
            0.1.wait; // Brief delay for cleanup
            "Entity B → Entity A".postln;
            ~startEntityA.value;
        };
    }, '/entityB_done');
    
    "Entity callbacks set up.".postln;
};

// Control functions
~setupControlFunctions = {
    "Setting up control functions...".postln;
    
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

    // Start conversation - just kick off Entity A with source buffer
    ~startConversation = {
        "Starting conversation...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Debug buffer states
        ("Source buffer: " ++ ~sourceBuffer).postln;
        ("Buffer A: " ++ ~bufferA).postln;
        ("Buffer B: " ++ ~bufferB).postln;
        
        // Start with Entity A using source buffer
        "Entity A's turn (first turn)...".postln;
        ("Debug: Entity A using source buffer as input, bufferA as output").postln;
        Synth(\entityA, [\inBuf, ~sourceBuffer, \outBuf, ~bufferA]);
        "Entity A synth created".postln;
    };

    // Stop conversation - remove callbacks entirely
    ~stopConversation = {
        "Stopping conversation...".postln;
        
        // Free manual synth if running
        if(~synth.notNil) {
            try {
                ~synth.free;
                ("Freed: " ++ ~synth).postln;
            } {
                ("Synth already freed: " ++ ~synth).postln;
            };
        };
        
        // Remove OSC responders entirely - this stops the conversation
        // Entity synths will finish naturally and free themselves
        if(~entityAResponder.notNil) { ~entityAResponder.free; ~entityAResponder = nil };
        if(~entityBResponder.notNil) { ~entityBResponder.free; ~entityBResponder = nil };
        if(~debugResponderA.notNil) { ~debugResponderA.free; ~debugResponderA = nil };
        if(~debugResponderB.notNil) { ~debugResponderB.free; ~debugResponderB = nil };
        
        // Small delay to let individual frees complete
        0.1.wait;
        
        // Clear references
        ~synth = nil;
        "Conversation stopped.".postln;
    };
    
    // Keep old name for convenience
    ~stop = ~stopConversation;
    
    "Control functions loaded.".postln;
}; 