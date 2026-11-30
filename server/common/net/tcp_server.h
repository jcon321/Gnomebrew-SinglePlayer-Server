#pragma once

#include "tcp_connection.h"

namespace EQ
{
	namespace Net
	{
		class TCPServer
		{
		public:
			TCPServer();
			~TCPServer();

			int Listen(int port, bool ipv6, std::function<void(std::shared_ptr<TCPConnection>)> cb);
			int Listen(const std::string &addr, int port, bool ipv6, std::function<void(std::shared_ptr<TCPConnection>)> cb);
			void Close();
			void AddClient(uv_tcp_t *c);

		private:
			std::function<void(std::shared_ptr<TCPConnection>)> m_on_new_connection;
			uv_tcp_t *m_socket;
		};

		// Gnomebrew: the IPv4 address servers listen on when they aren't given one (TCPServer::Listen
		// without an address, and the UDP client listeners). "0.0.0.0" unless eqemu_config.json's
		// server.listen_address says; "127.0.0.1" keeps a single player server off the network (and
		// Windows Firewall from asking about it).
		void SetDefaultListenAddress(const std::string &addr);
		const std::string &DefaultListenAddress();
	}
}
