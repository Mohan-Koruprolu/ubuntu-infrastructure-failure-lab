import unittest
from unittest.mock import patch
import socket
from probe import probe

class ProbeTests(unittest.TestCase):
    @patch("probe.socket.getaddrinfo", side_effect=socket.gaierror("test"))
    def test_dns(self, mock):
        self.assertEqual(probe("example.invalid",80)["stage"],"dns")
    @patch("probe.socket.create_connection", side_effect=ConnectionRefusedError())
    @patch("probe.socket.getaddrinfo", return_value=[(0,0,0,"",("127.0.0.1",80))])
    def test_tcp(self, dns, connect):
        self.assertEqual(probe("localhost",80)["stage"],"tcp")
        self.assertFalse(probe("localhost",80)["ok"])
