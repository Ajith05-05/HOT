import 'package:socket_io_client/socket_io_client.dart' as IO;

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  late IO.Socket socket;

  void connect() {
    socket = IO.io('http://your-server-ip:3000', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
    });

    socket.connect();

    socket.onConnect((_) {
      print("Connected to socket.io server");
    });

    socket.onDisconnect((_) {
      print("Disconnected from socket.io");
    });
  }

  void joinRoom(String roomId) {
    socket.emit("join_room", roomId);
  }

  void sendMessage(Map<String, dynamic> messageData) {
    socket.emit("send_message", messageData);
  }

  void onMessageReceived(Function(dynamic) callback) {
    socket.on("receive_message", callback);
  }

  void dispose() {
    socket.dispose();
    // Perform any additional cleanup or disconnection logic
  }
}
