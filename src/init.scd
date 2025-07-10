// Initialization logic for Sound Conversation System

// Global buffer variables - only need source buffer now
~sourceBuffer = nil;

// Main initialization callback
~initSoundLooper = {
    "Server booted! Initializing Sound Conversation System...".postln;
    
    // Set up OSC responders ONCE at initialization
    ~setupEntityCallbacks.value;
    
    // Define SynthDefs
    ~setupSynthDefs.value;
    
    // Define control functions
    ~setupControlFunctions.value;
    
    // Load source buffer
    ~sourceBuffer = Buffer.read(s, "sitcom_laugh.wav".resolveRelative, action: {
        "Source buffer loaded successfully!".postln;
        "Source buffer info:".postln;
        ~sourceBuffer.numChannels.postln;
        ~sourceBuffer.numFrames.postln;
        ~sourceBuffer.sampleRate.postln;
        ("Server sample rate: " ++ s.sampleRate).postln;
        
        "System ready, starting conversation...".postln;
        ~startConversation.value;
    });
    
    "Sound conversation machine ready!".postln;
    "Commands:".postln;
    "  ~startConversation.value - Start entity conversation".postln;
    "  ~play.value             - Play source once".postln;
    "  ~stop.value             - Stop conversation".postln;
    "  ~testBeep.value         - Test audio".postln;
}; 