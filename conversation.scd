// Conversation logic for Sound Conversation System

// Global conversation state
~currentEntity = \A;
~conversationActive = false;
~entityA = nil;
~entityB = nil;
~synth = nil;

// OSC callback responders
~entityAResponder = nil;
~entityBResponder = nil;
~debugResponderA = nil;
~debugResponderB = nil;

// Explicit entity starting functions
~startEntityA = {
    "Entity A's turn...".postln;
    ("Debug: Entity A using bufferB as input, bufferA as output").postln;
    ~entityA = Synth(\entityA, [\inBuf, ~bufferB, \outBuf, ~bufferA]);
    ("Debug: Created Entity A synth: " ++ ~entityA).postln;
};

~startEntityB = {
    "Entity B's turn...".postln;
    ("Debug: Entity B using bufferA as input, bufferB as output").postln;
    ~entityB = Synth(\entityB, [\inBuf, ~bufferA, \outBuf, ~bufferB]);
    ("Debug: Created Entity B synth: " ++ ~entityB).postln;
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
    
    // Entity A done callback - single execution
    ~entityAResponder = OSCFunc({ |msg, time, addr, recvPort|
        ("Entity A finished! msg: " ++ msg).postln;
        // Clear synth reference so new ones can be created
        ~entityA = nil;
        if(~conversationActive) {
            // No need to copy - Entity A recorded directly into ~bufferA
            fork {
                0.1.wait; // Brief delay for cleanup
                "Switching to Entity B".postln;
                ~currentEntity = \B;
                ~nextEntityTurn.value;
            };
        };
    }, '/entityA_done');
    
    // Entity B done callback - single execution
    ~entityBResponder = OSCFunc({ |msg, time, addr, recvPort|
        ("Entity B finished! msg: " ++ msg).postln;
        // Clear synth reference so new ones can be created
        ~entityB = nil;
        if(~conversationActive) {
            // No need to copy - Entity B recorded directly into ~bufferB
            fork {
                0.1.wait; // Brief delay for cleanup
                "Switching to Entity A".postln;
                ~currentEntity = \A;
                ~nextEntityTurn.value;
            };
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

    // Start conversation between entities
    ~startConversation = {
        "Starting conversation...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Debug buffer states
        ("Source buffer: " ++ ~sourceBuffer).postln;
        ("Buffer A: " ++ ~bufferA).postln;
        ("Buffer B: " ++ ~bufferB).postln;
        
        // Initialize conversation state
        ~conversationActive = true;
        ~currentEntity = \A;
        
        // EXPLICIT FIRST TURN: Entity A uses source buffer
        "Entity A's turn (first turn)...".postln;
        ("Debug: Entity A using source buffer as input, bufferA as output").postln;
        ~entityA = Synth(\entityA, [\inBuf, ~sourceBuffer, \outBuf, ~bufferA]);
        ("Debug: Created Entity A synth: " ++ ~entityA).postln;
    };
    
    // Handle entity turns with explicit buffer routing
    ~nextEntityTurn = {
        if(~conversationActive) {
            // Guard against multiple simultaneous synths
            if(~currentEntity == \A && ~entityA.isNil) {
                ~startEntityA.value;  // Entity A always uses bufferB (after first turn)
            } {
                if(~currentEntity == \B && ~entityB.isNil) {
                    ~startEntityB.value;  // Entity B always uses bufferA
                } {
                    ("Debug: Skipping turn - synth already running. A: " ++ ~entityA ++ " B: " ++ ~entityB).postln;
                };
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
        if(~debugResponderA.notNil) { ~debugResponderA.free; ~debugResponderA = nil };
        if(~debugResponderB.notNil) { ~debugResponderB.free; ~debugResponderB = nil };
        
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
}; 