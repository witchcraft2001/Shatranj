Shatranj for Sprinter

Shatranj is a game of chess for two people. You can share one Sprinter
or play each other over a network. Your opponent can use another
Sprinter, a 48K ZX Spectrum, a ZX Spectrum Next, or the desktop version
of Shatranj for Windows, macOS or Linux.

Shatranj takes its name from an early form of chess in which the queen's
predecessor could move just one square diagonally. The game you play
here is modern chess, with the familiar queen, castling and en passant.

The rules
---------
Each player starts with 16 pieces on an eight-by-eight board. White
moves first, then the players take turns. The aim is to checkmate the
other king. To capture an opposing piece, move onto its square.

  The king moves one square in any direction.
  The queen moves any distance along a rank, file or diagonal.
  The rook moves horizontally or vertically. The bishop moves diagonally.
  The knight moves two squares in one direction and one at a right angle.
  Only the knight can jump over other pieces.
  A pawn moves one square straight ahead into an empty square. On its
  first move it can go two squares if both are empty. It captures one
  square diagonally forward.

A king under attack is in check. You must move the king to safety,
block the attack or capture the attacking piece. A move that leaves
your own king in check is illegal. If there is no escape, it is
checkmate. If it is your turn and you have no legal move but your king
is safe, it is stalemate and the game is drawn.

To castle, move your king two squares towards a rook. The rook crosses
over and lands next to the king. Both must be on their starting squares
and neither may have moved. The squares between them must be empty.
The king cannot castle out of, through or into check.

If an opposing pawn advances two squares and lands alongside yours,
your pawn can capture it en passant. Move diagonally onto the square
it passed over. You can do this only on the very next move. On Sprinter,
a pawn moved to the last rank with the board cursor becomes a queen
automatically.

Your first game on Sprinter
---------------------------
Unpack the archive into one directory. Keep the three DLLs alongside
SHATRANJ.EXE and run it from DSS. At Select Controller, use Left and
Right to choose Keyboard or a detected joystick, then press Enter.
Connected SprinterJoy ports appear as separate choices with their ISA slots.
The game offers to resume an interrupted local game when one is available.
For a new game, Network Setup opens. Press Esc there to share one
Sprinter and take turns at the board.

Use the arrow keys to move the cursor. To open with e2e4, put the cursor
on the white pawn on e2 and press Space. Move to e4 and press Space
again. On a joystick, use the select button for both presses. Selecting
the same piece a second time cancels your selection.

Playing over MQTT
-----------------
Both players connect to the same server. This usually works through a
home router without port forwarding. On Sprinter, bring up your network
adapter in DSS first.

1. Both players choose MQTT under Transport. One player chooses Host
   under Role, the other chooses Join. Sprinter can host a Spectrum
   or desktop player, and either can also host Sprinter. On Sprinter,
   Up and Down move between rows. Left and Right change an option.
   In a text field, Backspace erases the old value.

2. Both players must use the same Broker (server address) and Port.
   Sprinter and the standard ZX 48K and Next releases all default to
   broker.hivemq.com on port 1883. If both clients let you change the
   broker, you can use another public server such as test.mosquitto.org
   on port 1883, or your own MQTT server with plain TCP and no login.
   On ZX 48K and Next, the broker and port are built into the game.

3. On Sprinter, ZX 48K and Next, the host gets a six-character Room
   code such as NC7A2F. Tell your opponent the code shown on your
   screen. The guest enters it under Room. On Sprinter you can read it
   beside MQTT ROOM below the board, both while waiting and during
   play. To pick your own code for a game with a Spectrum, use up to
   six letters (A-Z) or digits. Anyone listening to that room on a
   public server can read the moves and chat.

4. The host chooses their own side under Color. The guest takes the
   other side. Pieces changes how the pieces look on your own screen.
   Move Hints highlights the squares your selected piece can move to.

5. The host connects first, then the guest. On Sprinter, highlight
   Connect and press Enter. A Sprinter host starts when the guest joins
   or offers to resume an eligible game. A 48K or Next host presses Space at READY - PRESS
   START. A desktop host clicks Start Game. On Sprinter, Your turn
   means you can move. Opponent turn means the other player is to move.

If you both connect but the game does not start, compare the broker,
port and room code, then check that one player is Host and the other
is Join. If the broker is down, try Direct or agree on another broker
if both clients let you change the address.

Playing over a direct connection
--------------------------------
On the same local network you can choose Direct. The host chooses Host,
a colour and a port (usually 5000), then selects Connect. A Sprinter
host displays its IP address. The other player chooses Join, enters that
address and the same port, then connects. For direct play over the
internet, the guest must be able to reach the host's TCP port.

Player names
------------
Open Setup from the board and select Name. Type up to ten letters, digits,
hyphens or underscores. The game converts letters to uppercase. Press
Backspace to shorten or clear the name, then Enter to accept the edit.
Choose Apply for the next connection or Save to remember it after restart.
Names appear above the White and Black move columns in Direct and MQTT.
An empty name displays the color label. Use a nickname for public rooms.

Continuing an interrupted game
------------------------------
After a restart, Resume last game? appears before Network Setup if a
local checkpoint is available. Press Y or the select button to return
directly to the saved board. Press N or the back button to open Network
Setup. Press Esc there to start a new local game.

For Direct or MQTT, reconnect with the same roles, host color and
connection settings. In Direct, use the host's address and port. In MQTT,
use the same broker and room. Once the guest is ready, the host presses
Y to offer the saved position. The guest presses Y at Load from opponent?.
Both resume from the saved position and clocks. The host also restores
the saved move history. A refusal or expiry allows a new game and keeps
the checkpoint available for another recovery attempt.

During a game
-------------
Tab opens the menu. In FILE, Enter saves in an empty slot or loads an
occupied slot. Right or S requests overwrite, Left or E requests erase.
Confirm with Y or the select button, cancel with N or the back button.
FILE uses the Next STJ1 format with clocks and recorded moves.
Choose NET to open Network Setup. During an active connection, NET asks for confirmation.
Press Y to disconnect or N to stay connected. After disconnecting,
choose NET again to open Network Setup.
To chat with your opponent, press Enter, type your message and press
Enter again. The same line also accepts these commands.

  /draw       offer a draw
  /takeback   ask your opponent to take back the last move
  /resign     resign the game

In network play, you have 60 seconds to answer a draw, takeback, reset
or load request. Press N to withdraw your own request while waiting
for an answer. After a load is accepted, wait for the transfer to finish.

A draw offer stays on screen while it is pending. For a draw or an exit
to DSS, choose Yes or No with the arrows or joystick. Press Enter, Space
or the controller select button to confirm. Y and N also work.
The notice records when a draw offer expires or is withdrawn.

After the game
--------------
Press S after checkmate, stalemate, an agreed draw or resignation to
see both sides' completed-turn times and captured material. Press any
key to return to the final position. A loaded or recovered game's
statistics start at the loaded position and are marked Partial sample.

For a new network game, the host presses Y or selects RESET, and the
guest accepts with Y. If the restart offer expires, the final position
and Game Stats are still available. The host can offer another game.
In a local game press Y or select RESET.

Shatranj by M. Ignacio Monge Garcia
Sprinter port by Dmitry Mikhalchenkov
FidoNet: 2:5030/1997.10
Downloads for other computers
https://github.com/IgnacioMonge/Shatranj/releases
