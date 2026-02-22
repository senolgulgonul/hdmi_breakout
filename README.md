Built a Breakout game running on Tang Nano 9K FPGA over HDMI 🎮

Used Gowin's DVI TX IP core (previously ported from GW2A-18C) to drive 1280x720@60Hz output — this time as a real-time game engine.

🧱 3×10 brick grid with bidirectional ball collision

🏓 Paddle controlled by 2 onboard buttons (S1/S2)

⚡ 60Hz game loop synced to vertical sync signal

🎯 Game state machine — auto-reset on miss, win detection

🖥️ Double-buffered display registers to eliminate rendering artifacts

This project was developed together with Claude (Anthropic's AI assistant) — a really effective workflow for iterating quickly on RTL 🤖

A great hands-on exercise for understanding HDMI video timing, synchronous game logic and clean RTL practices 💡
