// Main entry point for Sound Conversation System
// Loads all modules and starts the system

// Load all modules
"Loading Sound Conversation System...".postln;
"synthdefs.scd".loadRelative;
"conversation.scd".loadRelative;
"init.scd".loadRelative;

// Boot server and start system
s.waitForBoot({
    "All modules loaded. Starting Sound Conversation System...".postln;
    ~initSoundLooper.value;
}); 