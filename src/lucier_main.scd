// Alvin Lucier "I Am Sitting in a Room" Digital Simulation
// Main entry point - integrates with your existing system

"Loading Alvin Lucier Digital Simulation...".postln;

// Load the IR system
"ir.scd".loadRelative;

// Enhanced initialization that includes Lucier system
~initLucierMain = {
    "Initializing complete Lucier system...".postln;
    
    // Initialize the IR-based Lucier system
    ~initLucierSystem.value;
    
    // Load source audio (you can change this to any audio file)
    ~lucierSource = Buffer.read(s, "../asdf2.wav".resolveRelative, action: {
        "Lucier source audio loaded!".postln;
        ("Duration: " ++ ~lucierSource.duration ++ " seconds").postln;
        ("Channels: " ++ ~lucierSource.numChannels).postln;
        
        "=== ALVIN LUCIER DIGITAL SIMULATION READY ===".postln;
        "".postln;
        "COMMANDS:".postln;
        "  ~startLucierSimulation.value(~lucierSource) - Start the simulation".postln;
        "  ~stopLucierSimulation.value                - Stop the simulation".postln;
        "  ~setMaxIterations.value(n)                 - Set number of iterations (default: 20)".postln;
        "".postln;
        "PLAYBACK COMMANDS (after simulation):".postln;
        "  ~playIteration.value(n)                    - Play iteration n".postln;
        "  ~playAllIterations.value                   - Play all iterations in sequence".postln;
        "  ~exportIterations.value                    - Export all as WAV files".postln;
        "".postln;
        "ABOUT THE SIMULATION:".postln;
        "This recreates Alvin Lucier's 'I Am Sitting in a Room' using:".postln;
        "• Your impulse response (main_ir.wav) for room acoustics".postln;
        "• Convolution reverb to apply the room's acoustic signature".postln;
        "• Iterative recording: each iteration gets more 'room-colored'".postln;
        "• Progressive increase in room effect (20% → 80% wet signal)".postln;
        "".postln;
        "The room characteristics from your IR will gradually".postln;
        "transform the audio, emphasizing room resonances and".postln;
        "removing frequencies that don't resonate well in that space.".postln;
    });
};

// Boot server and start
s.waitForBoot({
    ~initLucierMain.value;
});
