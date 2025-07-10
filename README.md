# Sound Conversation System

A SuperCollider-based audio conversation system where two entities process and respond to each other's audio output, creating an evolving audio conversation.

## File Structure

The system is organized into modular files:

### `main.scd`

Main entry point that loads all modules and boots the server.

### `synthdefs.scd`

Contains all SynthDef definitions:

- `\playFile` - Simple file playback
- `\entityA` - Entity A processor with recording
- `\entityB` - Entity B processor with recording

### `conversation.scd`

Contains conversation logic:

- OSC callback system
- Entity turn management
- Start/stop controls
- Buffer routing logic

### `init.scd`

Contains initialization logic:

- Buffer management
- System setup
- Audio file loading

## Usage

### Starting the System

```supercollider
// Load and start the entire system
"main.scd".loadRelative;
```

### Available Commands

```supercollider
~startConversation.value  // Start entity conversation
~play.value              // Play source once
~stop.value              // Stop conversation
~testBeep.value          // Test audio
```

## How It Works

1. **Entity A** plays from source buffer, records to `~bufferA`
2. **Entity B** plays from `~bufferA`, records to `~bufferB`
3. **Entity A** plays from `~bufferB`, records to `~bufferA`
4. Process repeats, creating an evolving conversation

## Key Features

- **Modular Architecture**: Clean separation of concerns
- **Sample Rate Correction**: Handles source/server sample rate mismatches
- **Clean OSC Callbacks**: Single-fire message system
- **Proper Buffer Management**: Automatic allocation and cleanup
- **Real-time Audio Processing**: Simultaneous playback and recording

## Audio Requirements

Place your audio file as `sitcom_laugh.wav` in the same directory as the `.scd` files.

## Development

To modify the system:

- Edit SynthDefs in `synthdefs.scd`
- Edit conversation logic in `conversation.scd`
- Edit initialization in `init.scd`
- Keep `main.scd` as the simple entry point
