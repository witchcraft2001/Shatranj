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
is safe, it is stalemate and the game is drawn. On Sprinter the players
judge checkmate and stalemate themselves.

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
Right to choose your keyboard or joystick, then press Enter. Network
Setup opens next. To share one Sprinter, press Esc here and take turns
at the board.

Use the arrow keys to move the cursor. To open with e2e4, put the cursor
on the white pawn on e2 and press Space. Move to e4 and press Space
again. On a joystick, use the select button for both presses. Selecting
the same piece a second time cancels your selection.

Playing over MQTT
-----------------
Both players connect to the same server. This usually works through a
home router without port forwarding. On Sprinter, bring up your network
adapter in DSS first. Use NETUP for Wi-Fi. For an RTL8019A or a 3Com
3C509B, use NETCFG -i followed by IFUP from the card's software kit.

1. Both players choose MQTT under Transport. With two Sprinters, one
   player chooses Host under Role and the other chooses Join. For a game
   with a Spectrum or desktop player, choose Join on the Sprinter and
   Host on the other computer. In the Sprinter menu, Up and Down move
   between rows. Left and Right change an option. In a text field, use
   Backspace to erase the old value.

2. Check the Broker (server address) and Port on both computers.
   You can try a connection on either of these public servers.

     test.mosquitto.org   1883   Sprinter default
     broker.hivemq.com    1883   standard 48K and Next releases

   On the 48K Spectrum and Next, the broker and port are built into the
   game. When playing someone on a Spectrum, match their settings on
   your computer. Sprinter and desktop players can change the address.
   You can also use your own MQTT server if it accepts plain TCP
   connections without a username or password.

3. A 48K or Next host generates a six-character Room code when you
   select MQTT, for example NC7A2F. Copy the code shown on the host
   into Room on the Sprinter. The host's status line also shows it
   while waiting. If you choose your own code, use up to six letters
   (A-Z) or digits for a game with a Spectrum. Anyone listening to
   that room on a public server can read the moves and chat.

4. The host chooses their own side under Color. The guest takes the
   other side. Pieces changes how the pieces look on your own screen.
   Move Hints highlights the squares your selected piece can move to.

5. The host connects first, then the guest. On Sprinter, highlight
   Connect and press Enter. With two Sprinters the game starts
   automatically. A desktop host clicks Start Game once the guest has
   joined. A 48K or Next host presses Space at READY - PRESS START.
   On Sprinter, Your turn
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
address and the same port, then connects. If you see HOST NEEDS
CAP_LISTEN, let the other computer host or switch to MQTT. For direct
play over the internet, the guest must be able to reach the host's
TCP port.

During a game
-------------
Tab opens the menu. Use FILE to save or load a game. DISCC opens Network
Setup during local play and disconnects you during a network game.
To chat with your opponent, press Enter, type your message and press
Enter again. The same line also accepts these commands.

  /draw       offer a draw
  /takeback   ask your opponent to take back the last move
  /resign     resign the game

Shatranj by M. Ignacio Monge Garcia
Sprinter port by Dmitry Mikhalchenkov
FidoNet: 2:5030/1997.10
Downloads for other computers
https://github.com/IgnacioMonge/Shatranj/releases
