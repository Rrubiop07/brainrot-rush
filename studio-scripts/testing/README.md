# Studio Uvanito quick test

Install the server script in ServerScriptService and the client script in StarterPlayerScripts. Both exit outside Studio.

Press Play, then Test Uvanito on the right. The button pauses the old RoundManager, replaces active enemies with a single Uvanito, moves living testers to a temporary elevated court, heals them, and grants their selected unlocked match weapon. Walls let testers exercise collision recovery. Respawn Uvanito resets the encounter; use it again after dying. End Test removes the court, returns players to the lobby, and restarts normal rounds. Stopping Play also resets everything. Studio mock-profile XP follows the normal kill handler.

Verified in Studio: button appears, spawn and respawn create an attacking enemy with the starter gun; End Test clears the area and InMatch flag and returns to lobby. No live-server controls or test area are created.
