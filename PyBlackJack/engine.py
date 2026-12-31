import sys
from _pickle import Unpickler
from array import array
from _collections import deque
from io import BytesIO
from itertools import compress, repeat
from operator import getitem, itemgetter, setitem

BET=10
fb=int.from_bytes
L="little"
M=0xffffffff
SD=0x9e3779b9
NS=415*SD&M
TR=b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b\x0c\r\x0e\x0f\x10\x11\n\n\x0b\x0c\r\x0e\x0f\n\n\n\n\n\x0b\x0c \n\n\n\x0b\x0c\r'()\x06\x07\x08\t\x89\x04\x04\x04\x04\x0545&'()\x06;\n\n\n\n\n\n\x0b\x0c\r\x0e\x0fGHIJ\x0e\x0f\nNOPQRtuvwxy\x05\x06\x07\x08]^_\x06\x07\x08\tuvwxy\x05\x06k\\]^_\x06\x07rstuvwxy\x05\x06\x07\x08\t\x00\x00\x00\x00\x00\x84uvwxy\x05\x04\x04\x04\x05\x06\x07\x08\t\x00\x94\x95\x96\x97\x98\x04\x04\x04\x04\x04\x05\x06\x07\x08\t\xab\xac\x06\x07\x08\t\x04\xaa\xab\xac\x06\x07\x08\t\x04\x04\x04\x04\x04\x05\xb7\xb8\xa9\xaa\xab\xac\x06\xbe\xbf\xc0\xc1\xc2\xc3tuvwxy\x05\x06\x07\x08\xce\xcf\xd0`\x07\x08\tuvwxy\x05\xdb\xdc\xcd\xce\xcf\xd0`\xe2\xe3\xe4\xe5\xe6\xe7\xe8\xe9\x89\x04\x04\x04\x04\x05\x06\x07\x08\t()\x06\x07\x08\t\x89\xfb\xfc\xfd\xfe\xff"
TRL=b'\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b\x0c\r\x0e\x0f\x03\x03\n\n\x0b\x0c\r\x0e\x0f\n\n\n\n\n\x0b\x0c\x03\n\n\n\x0b\x0c\r\x03\x03\x03\x06\x07\x08\t\x03\x04\x04\x04\x04\x05\x03\x03\x03\x03\x03\x03\x06\x03\n\n\n\n\n\n\x0b\x0c\r\x0e\x0f\x03\x03\x03\x03\x0e\x0f\n\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x05\x06\x07\x08\x03\x03\x03\x06\x07\x08\t\x03\x03\x03\x03\x03\x05\x06\x03\x03\x03\x03\x03\x06\x07\x03\x03\x03\x03\x03\x03\x03\x03\x05\x06\x07\x08\t\x00\x00\x00\x00\x00\x03\x03\x03\x03\x03\x03\x05\x04\x04\x04\x05\x06\x07\x08\t\x00\x03\x03\x03\x03\x03\x04\x04\x04\x04\x04\x05\x06\x07\x08\t\x03\x03\x06\x07\x08\t\x04\x03\x03\x03\x06\x07\x08\t\x04\x04\x04\x04\x04\x05\x03\x03\x03\x03\x03\x03\x06\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x05\x06\x07\x08\x03\x03\x03\x03\x07\x08\t\x03\x03\x03\x03\x03\x05\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x04\x04\x04\x04\x05\x06\x07\x08\t\x03\x03\x06\x07\x08\t\x03\x03\x03\x03\x03\x03'
TD=b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b\x0c\r\x0e\x0f\x10\x11\x12\x13\x14\x15\x16&'()*+\x05\x06\x07\x08>?\x05\x06\x07\x08\t()*+\x05\x06\x07\x08\t\x00\x00\x00\x00\x006'()*+\x05=>?\x05\x06\x07\x08\t'()*+JK<=>?\x05QRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\x7f\x80\x81\x82\x83\x84\x85\x86\x87\x88\x89\x8a\x8b\x8c\x8d\x8e\x8f\x90\x91\x92\x93\x94\x95\x96\x97\x98\x99\x9a\x9b\x9c\x9d\x9e\x9f\xa0\xa1\xa2\xa3\xa4\xa5\xa6\xa7\xa8\xa9\xaa\xab\xac\xad\xae\xaf\xb0\xb1\xb2\xb3\xb4\xb5\xb6\xb7\xb8\xb9\xba\xbb\xbc\xbd\xbe\xbf\xc0\xc1\xc2\xc3\xc4\xc5\xc6\xc7\xc8\xc9\xca\xcb\xcc\xcd\xce\xcf\xd0\xd1\xd2\xd3\xd4\xd5\xd6\xd7\xd8\xd9\xda\xdb\xdc\xdd\xde\xdf\xe0\xe1\xe2\xe3\xe4\xe5\xe6\xe7\xe8\xe9\xea\xeb\xec\xed\xee\xef\xf0\xf1\xf2\xf3\xf4\xf5\xf6\xf7\xf8\xf9\xfa\xfb\xfc\xfd\xfe\xff"
TDL=b'\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b\x0c\r\x0e\x0f\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x05\x06\x07\x08\x03\x03\x05\x06\x07\x08\t\x03\x03\x03\x03\x05\x06\x07\x08\t\x00\x00\x00\x00\x00\x03\x03\x03\x03\x03\x03\x05\x03\x03\x03\x05\x06\x07\x08\t\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x05\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03'
TC=b'\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\n\n\x14\x14\x1e(22<2\x00\x00\x00\x00\x00\nFPPPPZdnx2\x00\x00\x00\x00\x00\nP\x82PPZdnx\x8c2\x00\x00\x00\x00\x00\x14PP\x96Zdnx\x8c\xa02\x00\x00\x00\x00\x00\x14PPZdnx\x8c\xa0\xaa2\x00\x00\x00\x00\x00\x1ePZdn\xb4\x8c\xa0\xaa\xbe2\x00\x00\x00\x00\x00(Zdnx\x8c\xc8\xaa\xbe22\x00\x00\x00\x00\x002dnx\x8c\xa0\xaa\x00222\x00\x00\x00\x00\x002nx\x8c\xa0\xaa\xbe2\xd222\x00\x00\x00\x00\x00<x\x8c\xa0\xaa\xbe22222\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00'
THS=b'\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x00\x01\x00\x00\x03\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x01\x00\x03\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x03\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x03\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x04\x00\x00\x00\x00\x00\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x02\x00\x00\x00\x00\x00\x03\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x00\x00\x00\x00\x00\x04\x00\x00\x00\x00\x00\x00\x01\x00\x03\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x05\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00'
TA=b"\x03\x03\x03\x03\x03\x03\x03\x03\x03\x04\xcc%%\xa8\x10[[\xcc\xcc\x04\xce''\x12\x12]]\xce\xce\x04\xd0)\x14\x14\x14__\xd0\xd0\x04`\x06\x15\x15\x15\x06\x06``\x04\x04\x04\x04\x04\x04\x04\x04\x04\x04\x04\x01\x01\x01\x01\x01\x01\x01\x01\x01\t\xbd\x03\x03\x03\x03\x03L\xbd\xbd\x04\xbd\xe2\xe2\x91\x91LL\xbd\xbd\x04\xc2\xe7:::QQ\xc2\xc2\x04\xc3;;;;;;;\xc3\x04t<<<<<<<<\x04u\x89\x89\x04\x04uuuu\x04\xbf\x03\x03\x03\x03\x03N\xbf\xbf\x04v\x04\x04\x04\x04vvvv\x04\xc1\xe6\xe6\x95\x03PP\xc1\xc1\x04w\x04\x04\x04\x04wwww\x04x\x04\x04\x04\x04xxxx\x04u\x03\x03\x03\x03uuuu\x04y\x04\x04\x04\x04yyyy\x04w\x03\x03\x03\x03\x03www\x04\x06\x03\x03\x03\x03\x06\x03\x03\x06\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
TO=b"\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00;<=>?\x05\x06\x07\x08\x01\x00\x00\x00\x00\x00\x00<\x10\x11\x12\x13\x14\x15\x16&'\x00\x00\x00\x00\x00\x00=\x11\x12\x13\x14\x15\x16&'(\x00\x00\x00\x00\x00\x00>\x12\x13\x14\x15\x16&'()\x00\x00\x00\x00\x00\x00?\x13\x14\x15\x16&'()*\x00\x00\x00\x00\x00\x00\x05\x14\x15\x16&'()*+\x00\x00\x00\x00\x00\x00\x06\x15\x16&'()*+\x05\x00\x00\x00\x00\x00\x00\x07\x16&'()*+\x05\x06\x00\x00\x00\x00\x00\x00\x08&'()*+\x05\x06\x07\x00\x00\x00\x00\x00\x00\x01'()*+\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
TU=b'\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\t\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\t\x01\x02\x03\x04\x04\x05\x06\x07\x08\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00'
TP=b'\x02\x07\x00\x80\x06\x06\x06\x06\x06\x06\x08\x08\x08\x08\x08\x08\x02\x07\x00\x80\x02\x02\x02\x02\x02\x04\x00\x00\x00\x00\x00\x00\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x02\x07\x00\x80\x02\x04\x06\x06\x06\x06\x00\x04\x08\x08\x08\x08\x02\x07\x00\x80\x02\x02\x04\x06\x06\x06\x00\x00\x04\x08\x08\x08\x02\x07\x00\x80\x02\x02\x02\x04\x06\x06\x00\x00\x00\x04\x08\x08\x02\x07\x00\x80\x02\x02\x02\x02\x04\x06\x00\x00\x00\x00\x04\x08\x02\x07\x00\x80\x02\x02\x02\x02\x02\x04\x00\x00\x00\x00\x00\x04\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80\x80'
TP2=b'\x02\x07\x00@\x06\x06\x06\x06\x06\x06\x08\x08\x08\x08\x08\x08\x02\x07\x00@\x02\x02\x02\x02\x02\x04\x00\x00\x00\x00\x00\x00@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@\x02\x07\x00@\x02\x04\x06\x06\x06\x06\x00\x04\x08\x08\x08\x08\x02\x07\x00@\x02\x02\x04\x06\x06\x06\x00\x00\x04\x08\x08\x08\x02\x07\x00@\x02\x02\x02\x04\x06\x06\x00\x00\x00\x04\x08\x08\x02\x07\x00@\x02\x02\x02\x02\x04\x06\x00\x00\x00\x00\x04\x08\x02\x07\x00@\x02\x02\x02\x02\x02\x04\x00\x00\x00\x00\x00\x04@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@@'
RK=b'\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\x01\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\x07\x08\t\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\x02\x03\x04\x05\x06\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n'
HB=b'\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x02\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03\x03'
OP=(0,
(0,(0,3,204,205,206,207,208,96,7,8,1),(0,204,189,190,191,192,193,194,195,116,117),(0,205,190,191,192,193,194,195,116,117,118),(0,206,191,192,193,194,195,116,117,118,119),(0,207,192,193,194,195,116,117,118,119,120),(0,208,193,194,195,116,117,118,119,120,121),(0,96,194,195,116,117,118,119,120,121,5),(0,7,195,116,117,118,119,120,3,5,6),(0,8,116,117,118,119,120,121,5,6,7),(0,1,117,118,119,120,121,5,6,7,8)),
(0,(0,3,37,38,39,40,41,6,7,8,1),(0,37,3,227,228,229,230,231,59,60,137),(0,38,227,3,229,230,231,59,60,137,4),(0,39,228,229,230,231,59,60,137,4,4),(0,40,229,230,231,59,60,137,4,4,4),(0,41,230,231,59,60,3,4,4,4,4),(0,6,231,59,60,137,4,3,4,4,5),(0,7,59,60,137,4,4,4,3,5,6),(0,8,60,137,4,4,4,4,5,3,7),(0,1,137,4,4,4,4,5,6,7,8)),
(0,(0,3,37,38,39,40,20,21,7,8,1),(0,37,3,227,228,229,230,58,59,60,137),(0,38,227,3,229,230,58,59,60,137,4),(0,39,228,229,230,58,59,60,137,4,4),(0,40,229,230,58,59,60,137,4,4,4),(0,20,230,58,59,60,3,4,4,4,4),(0,21,58,59,60,137,4,3,4,4,5),(0,7,59,60,137,4,4,4,3,5,6),(0,8,60,137,4,4,4,4,5,3,7),(0,1,137,4,4,4,4,5,6,7,8)),
(0,(0,3,168,169,18,19,20,21,7,8,1),(0,168,3,146,147,148,149,58,59,60,4),(0,169,146,3,148,149,58,59,60,4,4),(0,18,147,148,149,58,59,60,4,4,4),(0,19,148,149,58,59,60,4,4,4,4),(0,20,149,58,59,60,3,4,4,4,4),(0,21,58,59,60,4,4,3,4,4,5),(0,7,59,60,4,4,4,4,3,5,6),(0,8,60,4,4,4,4,4,5,3,7),(0,1,4,4,4,4,4,5,6,7,8)),
(0,(0,3,16,17,18,19,20,21,7,8,1),(0,16,3,146,147,148,149,58,59,60,4),(0,17,146,3,148,149,58,59,60,4,4),(0,18,147,148,3,58,59,60,4,4,4),(0,19,148,149,58,59,60,4,4,4,4),(0,20,149,58,59,60,3,4,4,4,4),(0,21,58,59,60,4,4,3,4,4,5),(0,7,59,60,4,4,4,4,3,5,6),(0,8,60,4,4,4,4,4,5,3,7),(0,1,4,4,4,4,4,5,6,7,8)),
(0,(0,3,16,17,18,19,20,21,7,8,1),(0,16,3,146,147,148,149,58,59,60,4),(0,17,146,3,148,149,58,59,60,4,4),(0,18,147,148,3,58,59,60,4,4,4),(0,19,148,149,58,59,60,4,4,4,4),(0,20,149,58,59,60,3,4,4,4,4),(0,21,58,59,60,4,4,3,4,4,5),(0,7,59,60,4,4,4,4,3,5,6),(0,8,60,4,4,4,4,4,5,3,7),(0,1,4,4,4,4,4,5,6,7,8)),
(0,(0,3,91,92,93,94,95,6,7,8,1),(0,91,3,77,78,79,80,81,59,60,117),(0,92,77,3,79,80,81,59,60,117,118),(0,93,78,79,80,81,59,60,117,118,119),(0,94,79,80,81,59,60,117,118,119,120),(0,95,80,81,59,60,117,118,119,120,121),(0,6,81,59,60,117,118,3,120,121,5),(0,7,59,60,117,118,119,120,3,5,6),(0,8,60,117,118,119,120,121,5,6,7),(0,1,117,118,119,120,121,5,6,7,8)),
(0,(0,3,91,92,93,94,95,6,7,8,1),(0,91,76,77,78,79,80,81,59,60,117),(0,92,77,78,79,80,81,59,60,117,118),(0,93,78,79,80,81,59,60,117,118,119),(0,94,79,80,81,59,60,117,118,119,120),(0,95,80,81,59,60,117,118,119,120,121),(0,6,81,59,60,117,118,119,120,121,5),(0,7,59,60,117,118,119,120,3,5,6),(0,8,60,117,118,119,120,121,5,3,7),(0,1,117,118,119,120,121,5,6,7,8)),
(0,(0,3,204,205,206,207,208,96,7,8,1),(0,204,189,190,191,192,193,194,59,60,117),(0,205,190,191,192,193,194,59,60,117,118),(0,206,191,192,193,194,59,60,117,118,119),(0,207,192,193,194,59,60,117,118,119,120),(0,208,193,194,59,60,117,118,119,120,121),(0,96,194,59,60,117,118,119,120,121,5),(0,7,59,60,117,118,119,120,3,5,6),(0,8,60,117,118,119,120,121,5,3,7),(0,1,117,118,119,120,121,5,6,7,8)),
(0,(0,3,204,205,206,207,208,96,7,8,1),(0,204,189,190,191,192,193,194,195,60,117),(0,205,190,191,192,193,194,195,60,117,118),(0,206,191,192,193,194,195,60,117,118,119),(0,207,192,193,194,195,60,117,118,119,120),(0,208,193,194,195,60,117,118,119,120,121),(0,96,194,195,60,117,118,119,120,121,5),(0,7,195,60,117,118,119,120,3,5,6),(0,8,60,117,118,119,120,121,5,6,7),(0,1,117,118,119,120,121,5,6,7,8)))
OPN=(0,(0,4,4,4,4,4,4,4,4,4,9),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,4,4,4,4,4,4,4,4,4,4),(0,9,4,4,4,4,4,4,4,4,4))
NSP=(0,(0,0,189,191,193,195,117,119,121,6,8),(0,0,256,228,230,59,137,4,4,6,8),(0,0,256,228,230,59,137,4,4,6,8),(0,0,257,147,149,59,4,4,4,6,8),(0,0,257,147,149,59,4,4,4,6,8),(0,0,257,147,149,59,4,4,4,6,8),(0,0,76,78,80,59,117,119,121,6,8),(0,0,76,78,80,59,117,119,121,6,8),(0,0,189,191,193,59,117,119,121,6,8),(0,0,189,191,193,195,117,119,121,6,8))
DR={16:(0,10,10,10,11,12,13,14,15,10,10),17:(0,10,10,11,12,13,14,15,10,10,10),18:(0,10,11,12,13,14,15,10,10,10,10),19:(0,11,12,13,14,15,10,10,10,10,10),20:(0,12,13,14,15,10,10,10,10,10,11),21:(0,13,14,15,10,10,10,10,10,11,12),37:(0,38,39,40,41,6,7,8,9,137,4),38:(0,39,40,41,6,7,8,9,137,4,4),39:(0,40,41,6,7,8,9,137,4,4,4),40:(0,41,6,7,8,9,137,4,4,4,4),41:(0,6,7,8,9,137,4,4,4,4,5),58:(0,14,10,10,10,10,10,10,11,12,13),59:(0,15,10,10,10,10,10,11,12,13,14),60:(0,10,10,10,10,10,11,12,13,14,15),76:(0,93,78,79,80,81,82,116,117,118,119),77:(0,94,79,80,81,82,116,117,118,119,120),78:(0,95,80,81,82,116,117,118,119,120,121),79:(0,6,81,82,116,117,118,119,120,121,5),80:(0,7,82,116,117,118,119,120,121,5,6),81:(0,8,116,117,118,119,120,121,5,6,7),82:(0,9,117,118,119,120,121,5,6,7,8),91:(0,92,93,94,95,6,7,8,9,117,118),92:(0,93,94,95,6,7,8,9,117,118,119),93:(0,94,95,6,7,8,9,117,118,119,120),94:(0,95,6,7,8,9,117,118,119,120,121),95:(0,6,7,8,9,117,118,119,120,121,5),96:(0,7,8,9,117,118,119,120,121,5,6),116:(0,117,118,119,120,121,5,6,7,8,9),117:(0,118,119,120,121,5,6,7,8,9,0),118:(0,119,120,121,5,6,7,8,9,0,0),119:(0,120,121,5,6,7,8,9,0,0,0),120:(0,121,5,6,7,8,9,0,0,0,0),121:(0,5,6,7,8,9,0,0,0,0,0),137:(0,4,4,4,4,5,6,7,8,9,0),146:(0,171,148,149,150,151,152,4,4,4,4),147:(0,172,149,150,151,152,4,4,4,4,4),148:(0,6,150,151,152,4,4,4,4,4,5),149:(0,7,151,152,4,4,4,4,4,5,6),150:(0,8,152,4,4,4,4,4,5,6,7),151:(0,9,4,4,4,4,4,5,6,7,8),152:(0,4,4,4,4,4,5,6,7,8,9),168:(0,169,170,171,172,6,7,8,9,4,4),169:(0,170,171,172,6,7,8,9,4,4,4),170:(0,171,172,6,7,8,9,4,4,4,4),171:(0,172,6,7,8,9,4,4,4,4,4),172:(0,6,7,8,9,4,4,4,4,4,5),189:(0,206,191,192,193,194,195,116,117,118,119),190:(0,207,192,193,194,195,116,117,118,119,120),191:(0,208,193,194,195,116,117,118,119,120,121),192:(0,96,194,195,116,117,118,119,120,121,5),193:(0,7,195,116,117,118,119,120,121,5,6),194:(0,8,116,117,118,119,120,121,5,6,7),195:(0,9,117,118,119,120,121,5,6,7,8),204:(0,205,206,207,208,96,7,8,9,117,118),205:(0,206,207,208,96,7,8,9,117,118,119),206:(0,207,208,96,7,8,9,117,118,119,120),207:(0,208,96,7,8,9,117,118,119,120,121),208:(0,96,7,8,9,117,118,119,120,121,5),227:(0,40,229,230,231,232,233,137,4,4,4),228:(0,41,230,231,232,233,137,4,4,4,4),229:(0,6,231,232,233,137,4,4,4,4,5),230:(0,7,232,233,137,4,4,4,4,5,6),231:(0,8,233,137,4,4,4,4,5,6,7),232:(0,9,137,4,4,4,4,5,6,7,8),233:(0,137,4,4,4,4,5,6,7,8,9),256:(0,39,228,229,230,231,232,233,137,4,4),257:(0,170,147,148,149,150,151,152,4,4,4)}
DR=[DR.get(i) for i in range(300)]
DD={16:(0,62,18,19,20,21,22,38,39,40,41),17:(0,63,19,20,21,22,38,39,40,41,42),18:(0,5,20,21,22,38,39,40,41,42,43),19:(0,6,21,22,38,39,40,41,42,43,5),20:(0,7,22,38,39,40,41,42,43,5,6),21:(0,8,38,39,40,41,42,43,5,6,7),22:(0,9,39,40,41,42,43,5,6,7,8),38:(0,39,40,41,42,43,5,6,7,8,9),39:(0,40,41,42,43,5,6,7,8,9,0),40:(0,41,42,43,5,6,7,8,9,0,0),41:(0,42,43,5,6,7,8,9,0,0,0),42:(0,43,5,6,7,8,9,0,0,0,0),43:(0,5,6,7,8,9,0,0,0,0,0),59:(0,60,61,62,63,5,6,7,8,9,39),60:(0,61,62,63,5,6,7,8,9,39,40),61:(0,62,63,5,6,7,8,9,39,40,41),62:(0,63,5,6,7,8,9,39,40,41,42),63:(0,5,6,7,8,9,39,40,41,42,43)}
DD=[DD.get(i) for i in range(128)]
DOP=(0,(0,59,60,61,62,63,5,6,7,8,1),(0,60,16,17,18,19,20,21,22,38,39),(0,61,17,18,19,20,21,22,38,39,40),(0,62,18,19,20,21,22,38,39,40,41),(0,63,19,20,21,22,38,39,40,41,42),(0,5,20,21,22,38,39,40,41,42,43),(0,6,21,22,38,39,40,41,42,43,5),(0,7,22,38,39,40,41,42,43,5,6),(0,8,38,39,40,41,42,43,5,6,7),(0,1,39,40,41,42,43,5,6,7,8))
PAY=((-2,3,-4,0,2,2,2,2,2,2,4,4,4,4,4,4),(-2,3,-4,0,-2,-2,-2,-2,-2,0,-4,-4,-4,-4,-4,-4),0,0,0,(-2,3,-4,0,-2,0,2,2,2,2,-4,0,4,4,4,4),(-2,3,-4,0,-2,-2,0,2,2,2,-4,-4,0,4,4,4),(-2,3,-4,0,-2,-2,-2,0,2,2,-4,-4,-4,0,4,4),(-2,3,-4,0,-2,-2,-2,-2,0,2,-4,-4,-4,-4,0,4),(-2,3,-4,0,-2,-2,-2,-2,-2,0,-4,-4,-4,-4,-4,0))
CARD=b"\x11BCDEF'()\n\n\n\n"
KEEP=b"\1"*365+b"\0"*24+b"\2"*312
SL=[slice(u,u+24) for u in range(700)]
SLS=[slice(u,u+27) for u in range(700)]
Z80=fb(b'\x80'*8192,L)
Z7F=fb(b'\x7f'*8192,L)
Z70=fb(b'p'*8192,L)
Z1F=fb(b'\x1f'*8192,L)
Z60=fb(b'`'*8192,L)
Z0F=fb(b'\x0f'*8192,L)
Z0C=fb(b'\x0c'*8192,L)
Z07=fb(b'\x07'*8192,L)
Z03=fb(b'\x03'*8192,L)
Z7D=fb(b'}'*8192,L)
Z01=fb(b'\x01'*8192,L)
Z10=fb(b'\x10'*8192,L)
Z73=fb(b's'*8192,L)
ZOS=fb(b'p'*8192,L)
Y0F=fb(b'\x0f'*40960,L)
Y60=fb(b'`'*40960,L)

class Shuffler:
 def __init__(self,S):
  self.S=S;W=S+1
  o=fb(b"\1\0\0\0\0\0\0\0"*W,L);self.o=o
  h=0x8000000080000000;l=h-1-0x80000000+0x80000000&0x7fffffff7fffffff
  self.H=o*h;self.N=o*0x7fffffff7fffffff
  hh=(0,o<<31,o<<63,o*h)
  k=[((a+1)*SD&M)|((a+3)*SD&M)<<32 for g in range(0,160,4) for a in (g,g+1)]+[((a+1)*SD&M)|((a+5)*SD&M)<<32 for g in range(160,384,8) for a in (g,g+2,g+1,g+3)]+[((a+1)*SD&M)|((a+3)*SD&M)<<32 for a in (384,385)]
  self.K=[(o*(x&0x7fffffff7fffffff),hh[(x>>31&1)|(x>>63)<<1]) for x in k]
  self.m16=o*0xffff0000ffff;self.m17=o*0x1ffff0001ffff
  self.mL=o*M;self.mH=self.mL<<32
  self.a0=o*(0x1ff<<32);self.a1=o*(0x1ff<<48);self.b0=(o*0x1ff)<<64|0x1ff;self.b1=(o*0x1ff0000)<<64|0x1ff0000
  self.r1=b"".join([b"j\0\0\0\0j"+I(i)+b"r\0\0\0\0000" for i in range(415,255,-1)])
  self.r2=b"".join([b"h\0h%cq\0000"%i for i in range(255,31,-1)])
  self.r3=b"".join([b"h\0h%cq\0000"%i for i in range(31,27,-1)])
  self.P1=bytearray(self.r1*S);self.P2=bytearray(self.r2*S);self.P3=bytearray(self.r3*S)
  self.Q1=array("Q",bytes(320*S));self.Q2=array("Q",bytes(224*S))
  y=o*0;v=[s*NS&M for s in range(S)];y=fb(array("Q",[x*0x100000001 for x in v]).tobytes(),L);self.Yl=y&self.N;self.Yh=y&self.H
 def cut(self,S):
  s=Shuffler.__new__(Shuffler);k=64*(self.S-S);s.S=S
  for x in ("o","H","N","m16","m17","mL","mH","a0","a1","b0","b1"): setattr(s,x,getattr(self,x)>>k)
  s.mH=s.mL<<32;s.K=[(a>>k,b>>k) for a,b in self.K];k=(1<<64*S)-1;s.Yl=self.Yl&k;s.Yh=self.Yh&k
  s.P1=self.P1[:2560*S];s.P2=self.P2[:1568*S];s.P3=self.P3[:28*S];s.Q1=self.Q1[:40*S];s.Q2=self.Q2[:28*S]
  return s
 def deal(self,seed):
  S=self.S;o=self.o;H=self.H;m16=self.m16;m17=self.m17;mL=self.mL;mH=self.mH;a0=self.a0;a1=self.a1;b0=self.b0;b1=self.b1;Q1=self.Q1;Q2=self.Q2;P1=self.P1;P2=self.P2
  y=seed*0x100000001;b=(self.Yl+(o>>64)*(y&0x7fffffff7fffffff))^self.Yh^(o>>64)*(y&0x8000000080000000)
  bl=b&self.N;bh=b&H;nb=8*S+16;hi=8*S+4;K=iter(self.K);n=416
  for g in range(40):
   k,h=next(K);t=(bl+k)^bh^h
   t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
   t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
   t^=(t>>15)&m17
   r=((t&mL)*n&a0)|((t&mH)*(n-2)&b0)
   k,h=next(K);t=(bl+k)^bh^h
   t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
   t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
   t^=(t>>15)&m17
   r|=((t&mL)*(n-1<<16)&a1)|((t&mH)*(n-3<<16)&b1)
   n-=4
   Q1[g::40]=array("Q",r.to_bytes(nb,L)[4:hi])
  for g in range(28):
   k,h=next(K);t=(bl+k)^bh^h
   t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
   t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
   t^=(t>>15)&m17
   r=((t&mL)*n&a0)|((t&mH)*(n-4)&b0)
   k,h=next(K);t=(bl+k)^bh^h
   t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
   t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
   t^=(t>>15)&m17
   r|=((t&mL)*(n-2<<16)&a1)|((t&mH)*(n-6<<16)&b1)
   k,h=next(K);t=(bl+k)^bh^h
   t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
   t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
   t^=(t>>15)&m17
   v=((t&mL)*(n-1)&a0)|((t&mH)*(n-5)&b0)
   k,h=next(K);t=(bl+k)^bh^h
   t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
   t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
   t^=(t>>15)&m17
   v|=((t&mL)*(n-3<<16)&a1)|((t&mH)*(n-7<<16)&b1)
   n-=8
   Q2[g::28]=array("Q",(r|v<<8).to_bytes(nb,L)[4:hi])
  k,h=next(K);t=(bl+k)^bh^h
  t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
  t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
  t^=(t>>15)&m17
  r=((t&mL)*n&a0)|((t&mH)*(n-2)&b0)
  k,h=next(K);t=(bl+k)^bh^h
  t^=(t>>16)&m16;t=(((t&mL)*0x21f0aaad)&mL)|(((t&mH)*0x21f0aaad)&mH)
  t^=(t>>15)&m17;t=(((t&mL)*0x735a2d97)&mL)|(((t&mH)*0x735a2d97)&mH)
  t^=(t>>15)&m17
  r|=((t&mL)*(n-1<<16)&a1)|((t&mH)*(n-3<<16)&b1)
  P3=self.P3;P3[1::7]=P3[5::7]=r.to_bytes(nb,L)[4:hi:2]
  J=Q1.tobytes();l=J[::2];h=J[1::2]
  P1[1::16]=l;P1[2::16]=h;P1[11::16]=l;P1[12::16]=h
  P2[1::7]=P2[5::7]=Q2.tobytes()
  A=memoryview(P1);B=memoryview(P2);C=memoryview(P3);out=[]
  for s in range(0,S,32):
   e=min(32,S-s);p=[b"\x95"+LQ(3+e*4168)+b"("]
   for q in range(s,s+e): p+=(b"j\xa0\1\0\0j\xa1\1\0\0R0",A[q*2560:q*2560+2560],B[q*1568:q*1568+1568],C[q*28:q*28+28])
   p.append(b"l.")
   FI.__init__(b"".join(p));UP.memo=PX;c=bytes(bytearray(UP.load()))
   for a in range(0,388*e,388): out.append(c[a:a+388]+PAD)
  return out
I=lambda x:x.to_bytes(4,L)
LQ=lambda x:x.to_bytes(8,L)
PAD=b"\n"*64
FI=BytesIO()
UP=Unpickler(FI)
class V(Unpickler):
 def persistent_load(self,p): return (setattr,(UP,"memo",PX))[int(p)]
p=b"".join([b"K%cr"%c+I(i)+b"0" for i,c in enumerate(CARD*32)])+b"P0\nr\xa0\1\0\0000P1\nr\xa1\1\0\0."
p=V(BytesIO(b"\x95"+LQ(len(p))+p))
PX=p.memo
p.load()

ON=fb(b"\1\0\0\0\0\0\0\0"*415,L);OM=ON*M;OK=fb(b"".join([LQ((i+1)*SD&M) for i in range(415)]),L)
def full(seed):
 c=list(CARD*32);t=(seed*ON+OK)&OM;t=((t^(t>>16)&OM)*0x21f0aaad)&OM;t=((t^(t>>15)&OM)*0x735a2d97)&OM;t^=(t>>15)&OM;i=415
 for r in memoryview(t.to_bytes(3320,L)).cast("Q"): j=r*(i+1)>>32;c[i],c[j]=c[j],c[i];i-=1
 return bytes(c[::-1])+PAD
T345=[bytes([min(127,64+-(-k*(416-u)//52)) for u in range(365)])+b"\x7f"*300 for k in (3,4,5,6)]
T6=T345.pop()

def slow(shoes,q,ix,ob,orc,nD,nr,Eb,w):
 X=[]
 for i in ix:
  us=q+ob[i];z=shoes[i][us:us+40]
  try:
   c=list(z.translate(RK));d=DOP[c[5]][c[11]];o=OPN if d==1 else OP[c[5]];u=12
   x0=o[c[0]][c[6]]
   if x0==3:
    r=c[0];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((0,y))
     else: x0=y
     k+=1
   else:
    while x0>15: x0=DR[x0][c[u]];u+=1
   x1=o[c[1]][c[7]]
   if x1==3:
    r=c[1];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((1,y))
     else: x1=y
     k+=1
   else:
    while x1>15: x1=DR[x1][c[u]];u+=1
   x2=o[c[2]][c[8]]
   if x2==3:
    r=c[2];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((2,y))
     else: x2=y
     k+=1
   else:
    while x2>15: x2=DR[x2][c[u]];u+=1
   x3=o[c[3]][c[9]]
   if x3==3:
    r=c[3];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((3,y))
     else: x3=y
     k+=1
   else:
    while x3>15: x3=DR[x3][c[u]];u+=1
   x4=o[c[4]][c[10]]
   if x4==3:
    r=c[4];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((4,y))
     else: x4=y
     k+=1
   else:
    while x4>15: x4=DR[x4][c[u]];u+=1
   if d>15:
    if x0>2 or x1>2 or x2>2 or x3>2 or x4>2 or X and max([y for r,y in X])>2:
     while d>15: d=DD[d][c[u]];u+=1
    else: d=0
  except IndexError:
   z=shoes[i][us:us+99];X=[]
   c=list(z.translate(RK));d=DOP[c[5]][c[11]];o=OPN if d==1 else OP[c[5]];u=12
   x0=o[c[0]][c[6]]
   if x0==3:
    r=c[0];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((0,y))
     else: x0=y
     k+=1
   else:
    while x0>15: x0=DR[x0][c[u]];u+=1
   x1=o[c[1]][c[7]]
   if x1==3:
    r=c[1];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((1,y))
     else: x1=y
     k+=1
   else:
    while x1>15: x1=DR[x1][c[u]];u+=1
   x2=o[c[2]][c[8]]
   if x2==3:
    r=c[2];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((2,y))
     else: x2=y
     k+=1
   else:
    while x2>15: x2=DR[x2][c[u]];u+=1
   x3=o[c[3]][c[9]]
   if x3==3:
    r=c[3];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((3,y))
     else: x3=y
     k+=1
   else:
    while x3>15: x3=DR[x3][c[u]];u+=1
   x4=o[c[4]][c[10]]
   if x4==3:
    r=c[4];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((4,y))
     else: x4=y
     k+=1
   else:
    while x4>15: x4=DR[x4][c[u]];u+=1
   if d>15:
    if x0>2 or x1>2 or x2>2 or x3>2 or x4>2 or X and max([y for r,y in X])>2:
     while d>15: d=DD[d][c[u]];u+=1
    else: d=0
  if us+u>388:
   z=shoes[i];z=full(BASE[1]+BASE[0].index(z)*NS)[us:us+99];X=[]
   c=list(z.translate(RK));d=DOP[c[5]][c[11]];o=OPN if d==1 else OP[c[5]];u=12
   x0=o[c[0]][c[6]]
   if x0==3:
    r=c[0];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((0,y))
     else: x0=y
     k+=1
   else:
    while x0>15: x0=DR[x0][c[u]];u+=1
   x1=o[c[1]][c[7]]
   if x1==3:
    r=c[1];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((1,y))
     else: x1=y
     k+=1
   else:
    while x1>15: x1=DR[x1][c[u]];u+=1
   x2=o[c[2]][c[8]]
   if x2==3:
    r=c[2];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((2,y))
     else: x2=y
     k+=1
   else:
    while x2>15: x2=DR[x2][c[u]];u+=1
   x3=o[c[3]][c[9]]
   if x3==3:
    r=c[3];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((3,y))
     else: x3=y
     k+=1
   else:
    while x3>15: x3=DR[x3][c[u]];u+=1
   x4=o[c[4]][c[10]]
   if x4==3:
    r=c[4];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((4,y))
     else: x4=y
     k+=1
   else:
    while x4>15: x4=DR[x4][c[u]];u+=1
   if d>15:
    if x0>2 or x1>2 or x2>2 or x3>2 or x4>2 or X and max([y for r,y in X])>2:
     while d>15: d=DD[d][c[u]];u+=1
    else: d=0
  h=5*Eb[i]+5
  p=PAY[d];w[0]+=p[x0]*h;w[1]+=p[x1]*h;w[2]+=p[x2]*h;w[3]+=p[x3]*h;w[4]+=p[x4]*h
  if X:
   for r,y in X: w[r]+=p[y]*h
   X=[]
  nD[i]=ob[i]+u-12;nr[i]=orc[i]+sum(z[:u].translate(HB))-u
BASE=[None,0]
def tail(shoe,seed,rounds,w):
 us=rc=v=0;X=[]
 while v<rounds and us<365:
  v+=1;z=shoe[us:us+40]
  try:
   c=list(z.translate(RK));d=DOP[c[5]][c[11]];o=OPN if d==1 else OP[c[5]];u=12
   x0=o[c[0]][c[6]]
   if x0==3:
    r=c[0];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((0,y))
     else: x0=y
     k+=1
   else:
    while x0>15: x0=DR[x0][c[u]];u+=1
   x1=o[c[1]][c[7]]
   if x1==3:
    r=c[1];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((1,y))
     else: x1=y
     k+=1
   else:
    while x1>15: x1=DR[x1][c[u]];u+=1
   x2=o[c[2]][c[8]]
   if x2==3:
    r=c[2];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((2,y))
     else: x2=y
     k+=1
   else:
    while x2>15: x2=DR[x2][c[u]];u+=1
   x3=o[c[3]][c[9]]
   if x3==3:
    r=c[3];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((3,y))
     else: x3=y
     k+=1
   else:
    while x3>15: x3=DR[x3][c[u]];u+=1
   x4=o[c[4]][c[10]]
   if x4==3:
    r=c[4];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((4,y))
     else: x4=y
     k+=1
   else:
    while x4>15: x4=DR[x4][c[u]];u+=1
   if d>15:
    if x0>2 or x1>2 or x2>2 or x3>2 or x4>2 or X and max([y for r,y in X])>2:
     while d>15: d=DD[d][c[u]];u+=1
    else: d=0
  except IndexError:
   z=shoe[us:us+99];X=[]
   c=list(z.translate(RK));d=DOP[c[5]][c[11]];o=OPN if d==1 else OP[c[5]];u=12
   x0=o[c[0]][c[6]]
   if x0==3:
    r=c[0];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((0,y))
     else: x0=y
     k+=1
   else:
    while x0>15: x0=DR[x0][c[u]];u+=1
   x1=o[c[1]][c[7]]
   if x1==3:
    r=c[1];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((1,y))
     else: x1=y
     k+=1
   else:
    while x1>15: x1=DR[x1][c[u]];u+=1
   x2=o[c[2]][c[8]]
   if x2==3:
    r=c[2];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((2,y))
     else: x2=y
     k+=1
   else:
    while x2>15: x2=DR[x2][c[u]];u+=1
   x3=o[c[3]][c[9]]
   if x3==3:
    r=c[3];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((3,y))
     else: x3=y
     k+=1
   else:
    while x3>15: x3=DR[x3][c[u]];u+=1
   x4=o[c[4]][c[10]]
   if x4==3:
    r=c[4];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((4,y))
     else: x4=y
     k+=1
   else:
    while x4>15: x4=DR[x4][c[u]];u+=1
   if d>15:
    if x0>2 or x1>2 or x2>2 or x3>2 or x4>2 or X and max([y for r,y in X])>2:
     while d>15: d=DD[d][c[u]];u+=1
    else: d=0
  if us+u>388:
   shoe=full(seed);z=shoe[us:us+99];X=[]
   c=list(z.translate(RK));d=DOP[c[5]][c[11]];o=OPN if d==1 else OP[c[5]];u=12
   x0=o[c[0]][c[6]]
   if x0==3:
    r=c[0];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((0,y))
     else: x0=y
     k+=1
   else:
    while x0>15: x0=DR[x0][c[u]];u+=1
   x1=o[c[1]][c[7]]
   if x1==3:
    r=c[1];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((1,y))
     else: x1=y
     k+=1
   else:
    while x1>15: x1=DR[x1][c[u]];u+=1
   x2=o[c[2]][c[8]]
   if x2==3:
    r=c[2];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((2,y))
     else: x2=y
     k+=1
   else:
    while x2>15: x2=DR[x2][c[u]];u+=1
   x3=o[c[3]][c[9]]
   if x3==3:
    r=c[3];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((3,y))
     else: x3=y
     k+=1
   else:
    while x3>15: x3=DR[x3][c[u]];u+=1
   x4=o[c[4]][c[10]]
   if x4==3:
    r=c[4];nh=2;k=0
    while k<nh:
     b=c[u];u+=1
     if r==1: y=4 if b<6 and b>1 or b==1 else b-1
     else:
      y=o[r][b]
      if y==3:
       if nh<4: nh+=1;continue
       y=NSP[c[5]][r]
      while y>15: y=DR[y][c[u]];u+=1
     if k: X.append((4,y))
     else: x4=y
     k+=1
   else:
    while x4>15: x4=DR[x4][c[u]];u+=1
   if d>15:
    if x0>2 or x1>2 or x2>2 or x3>2 or x4>2 or X and max([y for r,y in X])>2:
     while d>15: d=DD[d][c[u]];u+=1
    else: d=0
  h=5*max(1,int(rc*52/(416-us))-1)
  p=PAY[d];w[0]+=p[x0]*h;w[1]+=p[x1]*h;w[2]+=p[x2]*h;w[3]+=p[x3]*h;w[4]+=p[x4]*h
  if X:
   for r,y in X: w[r]+=p[y]*h
   X=[]
  us+=u;rc+=sum(z[:u].translate(HB))-u
 return v

def sub(shoes,q,bb,ob,orc,Db,rcb,Eb,n,w,sx,sb):
 nD=bytearray(Db);nr=bytearray(rcb);ix=[];i=bb.find(b"\x80")
 while i>=0: ix.append(i);i=bb.find(b"\x80",i+1)
 if n<16: slow(shoes,q,ix,ob,orc,nD,nr,Eb,w);return bytes(nD),bytes(nr)
 k=8*(8192-n);n8=8*n;FF=(1<<n8)-1
 B80=Z80>>k;B7F=Z7F>>k;B70=Z70>>k;B1F=Z1F>>k;B60=Z60>>k;B0F=Z0F>>k;B07=Z07>>k;B3=Z03>>k;B7D=Z7D>>k;B01=Z01>>k;F0F=Y0F>>5*k;F60=Y60>>5*k
 G=itemgetter(*ix);Ds=bytes(G(ob))
 rows=b"".join(map(getitem,G(shoes),map(SLS[q:q+256].__getitem__,Ds)))
 N0=fb(rows[12::27],L)
 N1=fb(rows[13::27],L)
 N2=fb(rows[14::27],L)
 N3=fb(rows[15::27],L)
 N4=fb(rows[16::27],L)
 N5=fb(rows[17::27],L)
 N6=fb(rows[18::27],L)
 N7=fb(rows[19::27],L)
 N8=fb(rows[20::27],L)
 N9=fb(rows[21::27],L)
 N10=fb(rows[22::27],L)
 N11=fb(rows[23::27],L)
 N12=fb(rows[24::27],L)
 N13=fb(rows[25::27],L)
 N14=fb(rows[26::27],L)
 u=fb(rows[5::27],L);h=fb(rows[11::27],L)
 A=fb(b"".join((rows[0::27],rows[1::27],rows[2::27],rows[3::27],rows[4::27])),L);B=fb(b"".join((rows[6::27],rows[7::27],rows[8::27],rows[9::27],rows[10::27])),L)
 i=((u&B0F)|((h&B0F)<<4)).to_bytes(n,L)
 xd=fb(i.translate(TO),L);i=i.translate(TU);U=fb(i*5,L);U1=fb(i,L)
 H=((A&F60)+(B&F60))>>5
 hs=(H&FF)+((H>>n8)&FF)+((H>>2*n8)&FF)+((H>>3*n8)&FF)+(H>>4*n8)+(((u&B60)+(h&B60))>>5)
 A&=F0F;i=(A|((B&F0F)<<4)).to_bytes(5*n,L)
 X=fb((fb(i.translate(TC),L)+U).to_bytes(5*n,L).translate(TA),L)+fb(i.translate(THS),L)
 x0=X&FF;x1=(X>>n8)&FF;x2=(X>>2*n8)&FF;x3=(X>>3*n8)&FF;x4=X>>4*n8
 dr=0
 y=x0^B3;y=(((y&B7F)+B7F|y)&B80)^B80;y-=y>>7;R=A&y;w1=y|(y&B01)<<7;two=0
 y=x1^B3;y=(((y&B7F)+B7F|y)&B80)^B80;two|=y&w1;y-=y>>7;R|=(A>>1*n8)&y;w2=w1|y|(y&B01)<<7
 y=x2^B3;y=(((y&B7F)+B7F|y)&B80)^B80;two|=y&w2;y-=y>>7;R|=(A>>2*n8)&y;w3=w2|y|(y&B01)<<7
 y=x3^B3;y=(((y&B7F)+B7F|y)&B80)^B80;two|=y&w3;y-=y>>7;R|=(A>>3*n8)&y;w4=w3|y|(y&B01)<<7
 y=x4^B3;y=(((y&B7F)+B7F|y)&B80)^B80;two|=y&w4;y-=y>>7;R|=(A>>4*n8)&y;w5=w4|y|(y&B01)<<7
 y=R^B01;R+=(((y+B7F&B80)^B80)>>7)*10
 y0=x0
 y=y0^B3;y=(((y&B7F)+B7F|y)&B80)^B80;f=y>>7;y-=f;c=N0&y;hc=(c&B60)+f
 i=((c&B0F)<<4|R&y).to_bytes(n,L);y0^=(y0^(fb((fb(i.translate(TC),L)+(U1&y)).to_bytes(n,L).translate(TA),L)+fb(i.translate(THS),L)))&(y|f<<7)
 N0^=(N0^N1)&y
 N1^=(N1^N2)&y
 N2^=(N2^N3)&y
 N3^=(N3^N4)&y
 N4^=(N4^N5)&y
 N5^=(N5^N6)&y
 N6^=(N6^N7)&y
 N7^=(N7^N8)&y
 N8^=(N8^N9)&y
 N9^=(N9^N10)&y
 N10^=(N10^N11)&y
 N11^=(N11^N12)&y
 N12^=(N12^N13)&y
 N13^=(N13^N14)&y
 N14^=N14&y
 hs+=(hc>>5)&B07;dr+=f;hc=0
 e0=((y0&B7F)+B70|y0)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;y0=fb((y0+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e1=((y0&B7F)+B70|y0)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;y0=fb((y0+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e2=((y0&B7F)+B70|y0)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;y0=fb((y0+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e3=((y0&B7F)+B70|y0)&B80;f=e3>>7;m3=e3-f;c=N3&m3;hs+=(c&B60)>>5;dr+=f;y0=fb((y0+(c&B1F)).to_bytes(n,L).translate(TRL),L)
 N0^=(N0^N4)&m3
 N1^=(N1^N5)&m3
 N2^=(N2^N6)&m3
 N3^=(N3^N7)&m3
 N4^=(N4^N8)&m3
 N5^=(N5^N9)&m3
 N6^=(N6^N10)&m3
 N7^=(N7^N11)&m3
 N8^=(N8^N12)&m3
 N9^=(N9^N13)&m3
 N10^=(N10^N14)&m3
 N11^=N11&m3
 N12^=N12&m3
 N13^=N13&m3
 N14^=N14&m3
 m1^=m3;m0^=m1^m2
 N0^=(N0^N2)&m1
 N1^=(N1^N3)&m1
 N2^=(N2^N4)&m1
 N3^=(N3^N5)&m1
 N4^=(N4^N6)&m1
 N5^=(N5^N7)&m1
 N6^=(N6^N8)&m1
 N7^=(N7^N9)&m1
 N8^=(N8^N10)&m1
 N9^=(N9^N11)&m1
 N10^=(N10^N12)&m1
 N11^=(N11^N13)&m1
 N12^=(N12^N14)&m1
 N13^=N13&m1
 N14^=N14&m1
 N0^=(N0^N1)&m0
 N1^=(N1^N2)&m0
 N2^=(N2^N3)&m0
 N3^=(N3^N4)&m0
 N4^=(N4^N5)&m0
 N5^=(N5^N6)&m0
 N6^=(N6^N7)&m0
 N7^=(N7^N8)&m0
 N8^=(N8^N9)&m0
 N9^=(N9^N10)&m0
 N10^=(N10^N11)&m0
 N11^=(N11^N12)&m0
 N12^=(N12^N13)&m0
 N13^=(N13^N14)&m0
 N14^=N14&m0
 hs+=(hc>>5)&B07;dr+=hc&B1F
 y1=x1^((x1^x0)&w1)
 y=y1^B3;y=(((y&B7F)+B7F|y)&B80)^B80;f=y>>7;y-=f;c=N0&y;hc=(c&B60)+f
 i=((c&B0F)<<4|R&y).to_bytes(n,L);y1^=(y1^(fb((fb(i.translate(TC),L)+(U1&y)).to_bytes(n,L).translate(TA),L)+fb(i.translate(THS),L)))&(y|f<<7)
 N0^=(N0^N1)&y
 N1^=(N1^N2)&y
 N2^=(N2^N3)&y
 N3^=(N3^N4)&y
 N4^=(N4^N5)&y
 N5^=(N5^N6)&y
 N6^=(N6^N7)&y
 N7^=(N7^N8)&y
 N8^=(N8^N9)&y
 N9^=(N9^N10)&y
 N10^=(N10^N11)&y
 N11^=(N11^N12)&y
 N12^=(N12^N13)&y
 N13^=(N13^N14)&y
 N14^=N14&y
 hs+=(hc>>5)&B07;dr+=f;hc=0
 e0=((y1&B7F)+B70|y1)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;y1=fb((y1+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e1=((y1&B7F)+B70|y1)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;y1=fb((y1+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e2=((y1&B7F)+B70|y1)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;y1=fb((y1+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e3=((y1&B7F)+B70|y1)&B80;f=e3>>7;m3=e3-f;c=N3&m3;hs+=(c&B60)>>5;dr+=f;y1=fb((y1+(c&B1F)).to_bytes(n,L).translate(TRL),L)
 N0^=(N0^N4)&m3
 N1^=(N1^N5)&m3
 N2^=(N2^N6)&m3
 N3^=(N3^N7)&m3
 N4^=(N4^N8)&m3
 N5^=(N5^N9)&m3
 N6^=(N6^N10)&m3
 N7^=(N7^N11)&m3
 N8^=(N8^N12)&m3
 N9^=(N9^N13)&m3
 N10^=(N10^N14)&m3
 N11^=N11&m3
 N12^=N12&m3
 N13^=N13&m3
 N14^=N14&m3
 m1^=m3;m0^=m1^m2
 N0^=(N0^N2)&m1
 N1^=(N1^N3)&m1
 N2^=(N2^N4)&m1
 N3^=(N3^N5)&m1
 N4^=(N4^N6)&m1
 N5^=(N5^N7)&m1
 N6^=(N6^N8)&m1
 N7^=(N7^N9)&m1
 N8^=(N8^N10)&m1
 N9^=(N9^N11)&m1
 N10^=(N10^N12)&m1
 N11^=(N11^N13)&m1
 N12^=(N12^N14)&m1
 N13^=N13&m1
 N14^=N14&m1
 N0^=(N0^N1)&m0
 N1^=(N1^N2)&m0
 N2^=(N2^N3)&m0
 N3^=(N3^N4)&m0
 N4^=(N4^N5)&m0
 N5^=(N5^N6)&m0
 N6^=(N6^N7)&m0
 N7^=(N7^N8)&m0
 N8^=(N8^N9)&m0
 N9^=(N9^N10)&m0
 N10^=(N10^N11)&m0
 N11^=(N11^N12)&m0
 N12^=(N12^N13)&m0
 N13^=(N13^N14)&m0
 N14^=N14&m0
 hs+=(hc>>5)&B07;dr+=hc&B1F
 y2=x2^((x2^x1)&w2)
 y=y2^B3;y=(((y&B7F)+B7F|y)&B80)^B80;f=y>>7;y-=f;c=N0&y;hc=(c&B60)+f
 i=((c&B0F)<<4|R&y).to_bytes(n,L);y2^=(y2^(fb((fb(i.translate(TC),L)+(U1&y)).to_bytes(n,L).translate(TA),L)+fb(i.translate(THS),L)))&(y|f<<7)
 N0^=(N0^N1)&y
 N1^=(N1^N2)&y
 N2^=(N2^N3)&y
 N3^=(N3^N4)&y
 N4^=(N4^N5)&y
 N5^=(N5^N6)&y
 N6^=(N6^N7)&y
 N7^=(N7^N8)&y
 N8^=(N8^N9)&y
 N9^=(N9^N10)&y
 N10^=(N10^N11)&y
 N11^=(N11^N12)&y
 N12^=(N12^N13)&y
 N13^=(N13^N14)&y
 N14^=N14&y
 hs+=(hc>>5)&B07;dr+=f;hc=0
 e0=((y2&B7F)+B70|y2)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;y2=fb((y2+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e1=((y2&B7F)+B70|y2)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;y2=fb((y2+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e2=((y2&B7F)+B70|y2)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;y2=fb((y2+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e3=((y2&B7F)+B70|y2)&B80;f=e3>>7;m3=e3-f;c=N3&m3;hs+=(c&B60)>>5;dr+=f;y2=fb((y2+(c&B1F)).to_bytes(n,L).translate(TRL),L)
 N0^=(N0^N4)&m3
 N1^=(N1^N5)&m3
 N2^=(N2^N6)&m3
 N3^=(N3^N7)&m3
 N4^=(N4^N8)&m3
 N5^=(N5^N9)&m3
 N6^=(N6^N10)&m3
 N7^=(N7^N11)&m3
 N8^=(N8^N12)&m3
 N9^=(N9^N13)&m3
 N10^=(N10^N14)&m3
 N11^=N11&m3
 N12^=N12&m3
 N13^=N13&m3
 N14^=N14&m3
 m1^=m3;m0^=m1^m2
 N0^=(N0^N2)&m1
 N1^=(N1^N3)&m1
 N2^=(N2^N4)&m1
 N3^=(N3^N5)&m1
 N4^=(N4^N6)&m1
 N5^=(N5^N7)&m1
 N6^=(N6^N8)&m1
 N7^=(N7^N9)&m1
 N8^=(N8^N10)&m1
 N9^=(N9^N11)&m1
 N10^=(N10^N12)&m1
 N11^=(N11^N13)&m1
 N12^=(N12^N14)&m1
 N13^=N13&m1
 N14^=N14&m1
 N0^=(N0^N1)&m0
 N1^=(N1^N2)&m0
 N2^=(N2^N3)&m0
 N3^=(N3^N4)&m0
 N4^=(N4^N5)&m0
 N5^=(N5^N6)&m0
 N6^=(N6^N7)&m0
 N7^=(N7^N8)&m0
 N8^=(N8^N9)&m0
 N9^=(N9^N10)&m0
 N10^=(N10^N11)&m0
 N11^=(N11^N12)&m0
 N12^=(N12^N13)&m0
 N13^=(N13^N14)&m0
 N14^=N14&m0
 hs+=(hc>>5)&B07;dr+=hc&B1F
 y3=x3^((x3^x2)&w3)
 y=y3^B3;y=(((y&B7F)+B7F|y)&B80)^B80;f=y>>7;y-=f;c=N0&y;hc=(c&B60)+f
 i=((c&B0F)<<4|R&y).to_bytes(n,L);y3^=(y3^(fb((fb(i.translate(TC),L)+(U1&y)).to_bytes(n,L).translate(TA),L)+fb(i.translate(THS),L)))&(y|f<<7)
 N0^=(N0^N1)&y
 N1^=(N1^N2)&y
 N2^=(N2^N3)&y
 N3^=(N3^N4)&y
 N4^=(N4^N5)&y
 N5^=(N5^N6)&y
 N6^=(N6^N7)&y
 N7^=(N7^N8)&y
 N8^=(N8^N9)&y
 N9^=(N9^N10)&y
 N10^=(N10^N11)&y
 N11^=(N11^N12)&y
 N12^=(N12^N13)&y
 N13^=(N13^N14)&y
 N14^=N14&y
 hs+=(hc>>5)&B07;dr+=f;hc=0
 e0=((y3&B7F)+B70|y3)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;y3=fb((y3+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e1=((y3&B7F)+B70|y3)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;y3=fb((y3+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e2=((y3&B7F)+B70|y3)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;y3=fb((y3+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e3=((y3&B7F)+B70|y3)&B80;f=e3>>7;m3=e3-f;c=N3&m3;hs+=(c&B60)>>5;dr+=f;y3=fb((y3+(c&B1F)).to_bytes(n,L).translate(TRL),L)
 N0^=(N0^N4)&m3
 N1^=(N1^N5)&m3
 N2^=(N2^N6)&m3
 N3^=(N3^N7)&m3
 N4^=(N4^N8)&m3
 N5^=(N5^N9)&m3
 N6^=(N6^N10)&m3
 N7^=(N7^N11)&m3
 N8^=(N8^N12)&m3
 N9^=(N9^N13)&m3
 N10^=(N10^N14)&m3
 N11^=N11&m3
 N12^=N12&m3
 N13^=N13&m3
 N14^=N14&m3
 m1^=m3;m0^=m1^m2
 N0^=(N0^N2)&m1
 N1^=(N1^N3)&m1
 N2^=(N2^N4)&m1
 N3^=(N3^N5)&m1
 N4^=(N4^N6)&m1
 N5^=(N5^N7)&m1
 N6^=(N6^N8)&m1
 N7^=(N7^N9)&m1
 N8^=(N8^N10)&m1
 N9^=(N9^N11)&m1
 N10^=(N10^N12)&m1
 N11^=(N11^N13)&m1
 N12^=(N12^N14)&m1
 N13^=N13&m1
 N14^=N14&m1
 N0^=(N0^N1)&m0
 N1^=(N1^N2)&m0
 N2^=(N2^N3)&m0
 N3^=(N3^N4)&m0
 N4^=(N4^N5)&m0
 N5^=(N5^N6)&m0
 N6^=(N6^N7)&m0
 N7^=(N7^N8)&m0
 N8^=(N8^N9)&m0
 N9^=(N9^N10)&m0
 N10^=(N10^N11)&m0
 N11^=(N11^N12)&m0
 N12^=(N12^N13)&m0
 N13^=(N13^N14)&m0
 hs+=(hc>>5)&B07;dr+=hc&B1F
 y4=x4^((x4^x3)&w4)
 y=y4^B3;y=(((y&B7F)+B7F|y)&B80)^B80;f=y>>7;y-=f;c=N0&y;hc=(c&B60)+f
 i=((c&B0F)<<4|R&y).to_bytes(n,L);y4^=(y4^(fb((fb(i.translate(TC),L)+(U1&y)).to_bytes(n,L).translate(TA),L)+fb(i.translate(THS),L)))&(y|f<<7)
 N0^=(N0^N1)&y
 N1^=(N1^N2)&y
 N2^=(N2^N3)&y
 N3^=(N3^N4)&y
 N4^=(N4^N5)&y
 N5^=(N5^N6)&y
 N6^=(N6^N7)&y
 N7^=(N7^N8)&y
 N8^=(N8^N9)&y
 N9^=(N9^N10)&y
 N10^=(N10^N11)&y
 N11^=(N11^N12)&y
 N12^=(N12^N13)&y
 N13^=N13&y
 hs+=(hc>>5)&B07;dr+=f;hc=0
 e0=((y4&B7F)+B70|y4)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;y4=fb((y4+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e1=((y4&B7F)+B70|y4)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;y4=fb((y4+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e2=((y4&B7F)+B70|y4)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;y4=fb((y4+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e3=((y4&B7F)+B70|y4)&B80;f=e3>>7;m3=e3-f;c=N3&m3;hs+=(c&B60)>>5;dr+=f;y4=fb((y4+(c&B1F)).to_bytes(n,L).translate(TRL),L)
 N0^=(N0^N4)&m3
 N1^=(N1^N5)&m3
 N2^=(N2^N6)&m3
 N3^=(N3^N7)&m3
 N4^=(N4^N8)&m3
 N5^=(N5^N9)&m3
 N6^=(N6^N10)&m3
 N7^=(N7^N11)&m3
 N8^=(N8^N12)&m3
 N9^=(N9^N13)&m3
 N10^=N10&m3
 N11^=N11&m3
 m1^=m3;m0^=m1^m2
 N0^=(N0^N2)&m1
 N1^=(N1^N3)&m1
 N2^=(N2^N4)&m1
 N3^=(N3^N5)&m1
 N4^=(N4^N6)&m1
 N5^=(N5^N7)&m1
 N6^=(N6^N8)&m1
 N7^=(N7^N9)&m1
 N8^=(N8^N10)&m1
 N9^=(N9^N11)&m1
 N0^=(N0^N1)&m0
 N1^=(N1^N2)&m0
 N2^=(N2^N3)&m0
 N3^=(N3^N4)&m0
 N4^=(N4^N5)&m0
 N5^=(N5^N6)&m0
 N6^=(N6^N7)&m0
 N7^=(N7^N8)&m0
 N8^=(N8^N9)&m0
 hs+=(hc>>5)&B07;dr+=hc&B1F
 y5=x4&w5
 y=y5^B3;y=(((y&B7F)+B7F|y)&B80)^B80;f=y>>7;y-=f;c=N0&y;hc=(c&B60)+f
 i=((c&B0F)<<4|R&y).to_bytes(n,L);y5^=(y5^(fb((fb(i.translate(TC),L)+(U1&y)).to_bytes(n,L).translate(TA),L)+fb(i.translate(THS),L)))&(y|f<<7)
 N0^=(N0^N1)&y
 N1^=(N1^N2)&y
 N2^=(N2^N3)&y
 N3^=(N3^N4)&y
 N4^=(N4^N5)&y
 N5^=(N5^N6)&y
 N6^=(N6^N7)&y
 N7^=(N7^N8)&y
 N8^=N8&y
 hs+=(hc>>5)&B07;dr+=f;hc=0
 e0=((y5&B7F)+B70|y5)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;y5=fb((y5+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e1=((y5&B7F)+B70|y5)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;y5=fb((y5+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e2=((y5&B7F)+B70|y5)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;y5=fb((y5+(c&B1F)).to_bytes(n,L).translate(TR),L)
 e3=((y5&B7F)+B70|y5)&B80;f=e3>>7;m3=e3-f;c=N3&m3;hs+=(c&B60)>>5;dr+=f;y5=fb((y5+(c&B1F)).to_bytes(n,L).translate(TRL),L)
 N0^=(N0^N4)&m3
 N1^=(N1^N5)&m3
 N2^=(N2^N6)&m3
 N3^=(N3^N7)&m3
 N4^=(N4^N8)&m3
 N5^=N5&m3
 N6^=N6&m3
 m1^=m3;m0^=m1^m2
 N0^=(N0^N2)&m1
 N1^=(N1^N3)&m1
 N2^=(N2^N4)&m1
 N3^=(N3^N5)&m1
 N4^=(N4^N6)&m1
 N0^=(N0^N1)&m0
 N1^=(N1^N2)&m0
 N2^=(N2^N3)&m0
 N3^=(N3^N4)&m0
 hs+=(hc>>5)&B07;dr+=hc&B1F
 nd=((y0+B7D)|(y1+B7D)|(y2+B7D)|(y3+B7D)|(y4+B7D)|(y5+B7D))&B80;xd&=nd-(nd>>7)
 e=(xd+B70)&B80;f=e>>7;c=N0&(e-f);dr+=f;hc=c&B60;xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TD),L)
 e=(xd+B70)&B80;f=e>>7;c=N1&(e-f);dr+=f;hc+=c&B60;xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TD),L)
 e=(xd+B70)&B80;f=e>>7;c=N2&(e-f);dr+=f;hc+=c&B60;xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TD),L)
 e=(xd+B70)&B80;f=e>>7;c=N3&(e-f);dr+=f;hs+=(hc>>5)+((c&B60)>>5);xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TDL),L)
 dk=xd<<4;D=(fb(Ds,L)+dr).to_bytes(n,L)
 P=fb(b"".join([(x|dk).to_bytes(n,L) for x in (y0,y1,y2,y3,y4,y5)]).translate(TP2),L)
 p0=P&FF;p1=(P>>n8)&FF;p2=(P>>2*n8)&FF;p3=(P>>3*n8)&FF;p4=(P>>4*n8)&FF;p5=P>>5*n8
 bad=((p0|p1|p2|p3|p4|p5)<<1|two|(dr+(ZOS>>k)))&B80
 if q>121:
  i=D.translate(KEEP[q+12:q+268])
  if b"\2" in i: bad|=(fb(i,L)<<6)&B80
 y=B80^bad;y-=y>>7;M=fb(bytes(G(Eb)),L)&y;BFE=B7F<<1
 s0=p0+(p1&w1);s1=(p1^(p1&w1))+(p2&w2);s2=(p2^(p2&w2))+(p3&w3);s3=(p3^(p3&w3))+(p4&w4);s4=(p4^(p4&w4))+(p5&w5)
 v1=w1&B01;v2=(w2^w1)&B01;v3=(w3^w2)&B01;v4=(w4^w3)&B01;v5=(w5^w4)&B01
 b=0
 while 1:
  if y:
   a=sx[b];a[0]+=s0&y;a[1]+=s1&y;a[2]+=s2&y;a[3]+=s3&y;a[4]+=s4&y
   a=sb[b];k=(y&B01).bit_count();a[0]+=k+(v1&y).bit_count();a[1]+=k+(v2&y).bit_count();a[2]+=k+(v3&y).bit_count();a[3]+=k+(v4&y).bit_count();a[4]+=k+(v5&y).bit_count()
  if not M: break
  y=M&B01;y=(y<<7)-y;M=(M&BFE)>>1;b+=1
 deque(map(setitem,repeat(nD),ix,D),0)
 deque(map(setitem,repeat(nr),ix,(fb(bytes(G(orc)),L)+hs-(Z0C>>8*(8192-n))-dr).to_bytes(n,L)),0)
 if bad:
  bb=bad.to_bytes(n,L);i=bb.find(b"\x80");iy=[]
  while i>=0: iy.append(ix[i]);i=bb.find(b"\x80",i+1)
  slow(shoes,q,iy,ob,orc,nD,nr,Eb,w)
 return bytes(nD),bytes(nr)

BIT=[fb(bytes([1<<b])*8192,L) for b in range(7,-1,-1)]
def hsum(x):
 e=0
 for m in BIT: e+=e+(x&m).bit_count()
 return e
def flush(w,sx,sb):
 for b in range(8):
  a=sx[b];d=sb[b];v=5 if b<1 else 5<<b-1
  for s in range(5):
   x=a[s]
   if d[s]: w[s]+=v*(hsum(x)-4*d[s]);a[s]=0
   d[s]=0
def play(shoes):
 w=[0]*5;n=len(shoes);r=total=0;Db=bytes(n);rcb=b"\x40"*n
 a0=a1=a2=a3=a4=bias=0;ex=[[0]*5 for _ in range(8)];xb=[0]*8;sx=[[0]*5 for _ in range(8)];sb=[[0]*5 for _ in range(8)]
 bg=8192
 B80=Z80;B7F=Z7F;B70=Z70;B1F=Z1F;B60=Z60;B0F=Z0F;BC=Z0C;B07=Z07;B7D=Z7D;B01=Z01;B73=Z73;B10=Z10;F0F=Y0F;F60=Y60;BFE=B7F<<1
 FF=(1<<65536)-1;n8=8*n
 while n:
  if bg!=n:
   k=8*(bg-n);bg=n;n8=8*n;FF>>=k
   B80>>=k;B7F>>=k;B70>>=k;B1F>>=k;B60>>=k;B0F>>=k;BC>>=k;B07>>=k;B7D>>=k;B01>>=k;B73>>=k;B10>>=k;F0F>>=5*k;F60>>=5*k;BFE=B7F<<1
  q=12*r;rows=b"".join(map(getitem,shoes,map(SL[q:q+256].__getitem__,Db)))
  N0=fb(rows[12::24],L)
  N1=fb(rows[13::24],L)
  N2=fb(rows[14::24],L)
  N3=fb(rows[15::24],L)
  N4=fb(rows[16::24],L)
  N5=fb(rows[17::24],L)
  N6=fb(rows[18::24],L)
  N7=fb(rows[19::24],L)
  N8=fb(rows[20::24],L)
  N9=fb(rows[21::24],L)
  N10=fb(rows[22::24],L)
  N11=fb(rows[23::24],L)
  u=fb(rows[5::24],L);h=fb(rows[11::24],L)
  A=fb(b"".join((rows[0::24],rows[1::24],rows[2::24],rows[3::24],rows[4::24])),L);B=fb(b"".join((rows[6::24],rows[7::24],rows[8::24],rows[9::24],rows[10::24])),L)
  i=((u&B0F)|((h&B0F)<<4)).to_bytes(n,L)
  xd=fb(i.translate(TO),L);U=fb(i.translate(TU)*5,L)
  H=((A&F60)+(B&F60))>>5
  hs=(H&FF)+((H>>n8)&FF)+((H>>2*n8)&FF)+((H>>3*n8)&FF)+(H>>4*n8)+(((u&B60)+(h&B60))>>5)
  i=((A&F0F)|((B&F0F)<<4)).to_bytes(5*n,L)
  X=fb((fb(i.translate(TC),L)+U).to_bytes(5*n,L).translate(TA),L)+fb(i.translate(THS),L)
  x0=X&FF;x1=(X>>n8)&FF;x2=(X>>2*n8)&FF;x3=(X>>3*n8)&FF;x4=X>>4*n8
  rc=fb(rcb,L);rh=rc|B80;E=0
  if (rc+B10|rc-B10)&B80: return None
  for t in T345:
   M=(rh-fb(Db.translate(t[q:q+256]),L))&B80
   if not M: break
   E+=M>>7
  else:
   M=(rh-fb(Db.translate(T6[q:q+256]),L))&B80
   if M:
    t=M.to_bytes(n,L);v=bytearray(n);i=t.find(b"\x80")
    while i>=0: v[i]=(rcb[i]-64)*52//(416-q-Db[i])-5;i=t.find(b"\x80",i+1)
    E+=fb(v,L)
  dr=0
  hc=0
  e0=((x0&B7F)+B70|x0)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;x0=fb((x0+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e1=((x0&B7F)+B70|x0)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;x0=fb((x0+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e2=((x0&B7F)+B70|x0)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;x0=fb((x0+(c&B1F)).to_bytes(n,L).translate(TRL),L)
  N0^=(N0^N2)&m1
  N1^=(N1^N3)&m1
  N2^=(N2^N4)&m1
  N3^=(N3^N5)&m1
  N4^=(N4^N6)&m1
  N5^=(N5^N7)&m1
  N6^=(N6^N8)&m1
  N7^=(N7^N9)&m1
  N8^=(N8^N10)&m1
  N9^=(N9^N11)&m1
  N10^=N10&m1
  N11^=N11&m1
  m0^=m1^m2
  N0^=(N0^N1)&m0
  N1^=(N1^N2)&m0
  N2^=(N2^N3)&m0
  N3^=(N3^N4)&m0
  N4^=(N4^N5)&m0
  N5^=(N5^N6)&m0
  N6^=(N6^N7)&m0
  N7^=(N7^N8)&m0
  N8^=(N8^N9)&m0
  N9^=(N9^N10)&m0
  N10^=(N10^N11)&m0
  N11^=N11&m0
  hs+=(hc>>5)&B07;dr+=hc&B1F
  hc=0
  e0=((x1&B7F)+B70|x1)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;x1=fb((x1+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e1=((x1&B7F)+B70|x1)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;x1=fb((x1+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e2=((x1&B7F)+B70|x1)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;x1=fb((x1+(c&B1F)).to_bytes(n,L).translate(TRL),L)
  N0^=(N0^N2)&m1
  N1^=(N1^N3)&m1
  N2^=(N2^N4)&m1
  N3^=(N3^N5)&m1
  N4^=(N4^N6)&m1
  N5^=(N5^N7)&m1
  N6^=(N6^N8)&m1
  N7^=(N7^N9)&m1
  N8^=(N8^N10)&m1
  N9^=(N9^N11)&m1
  N10^=N10&m1
  N11^=N11&m1
  m0^=m1^m2
  N0^=(N0^N1)&m0
  N1^=(N1^N2)&m0
  N2^=(N2^N3)&m0
  N3^=(N3^N4)&m0
  N4^=(N4^N5)&m0
  N5^=(N5^N6)&m0
  N6^=(N6^N7)&m0
  N7^=(N7^N8)&m0
  N8^=(N8^N9)&m0
  N9^=(N9^N10)&m0
  N10^=(N10^N11)&m0
  N11^=N11&m0
  hs+=(hc>>5)&B07;dr+=hc&B1F
  hc=0
  e0=((x2&B7F)+B70|x2)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;x2=fb((x2+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e1=((x2&B7F)+B70|x2)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;x2=fb((x2+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e2=((x2&B7F)+B70|x2)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;x2=fb((x2+(c&B1F)).to_bytes(n,L).translate(TRL),L)
  N0^=(N0^N2)&m1
  N1^=(N1^N3)&m1
  N2^=(N2^N4)&m1
  N3^=(N3^N5)&m1
  N4^=(N4^N6)&m1
  N5^=(N5^N7)&m1
  N6^=(N6^N8)&m1
  N7^=(N7^N9)&m1
  N8^=(N8^N10)&m1
  N9^=(N9^N11)&m1
  N10^=N10&m1
  m0^=m1^m2
  N0^=(N0^N1)&m0
  N1^=(N1^N2)&m0
  N2^=(N2^N3)&m0
  N3^=(N3^N4)&m0
  N4^=(N4^N5)&m0
  N5^=(N5^N6)&m0
  N6^=(N6^N7)&m0
  N7^=(N7^N8)&m0
  N8^=(N8^N9)&m0
  N9^=(N9^N10)&m0
  hs+=(hc>>5)&B07;dr+=hc&B1F
  hc=0
  e0=((x3&B7F)+B70|x3)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;x3=fb((x3+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e1=((x3&B7F)+B70|x3)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;x3=fb((x3+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e2=((x3&B7F)+B70|x3)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;x3=fb((x3+(c&B1F)).to_bytes(n,L).translate(TRL),L)
  N0^=(N0^N2)&m1
  N1^=(N1^N3)&m1
  N2^=(N2^N4)&m1
  N3^=(N3^N5)&m1
  N4^=(N4^N6)&m1
  N5^=(N5^N7)&m1
  N6^=(N6^N8)&m1
  N7^=(N7^N9)&m1
  m0^=m1^m2
  N0^=(N0^N1)&m0
  N1^=(N1^N2)&m0
  N2^=(N2^N3)&m0
  N3^=(N3^N4)&m0
  N4^=(N4^N5)&m0
  N5^=(N5^N6)&m0
  N6^=(N6^N7)&m0
  hs+=(hc>>5)&B07;dr+=hc&B1F
  hc=0
  e0=((x4&B7F)+B70|x4)&B80;f=e0>>7;m0=e0-f;c=N0&m0;hc+=(c&B60)+f;x4=fb((x4+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e1=((x4&B7F)+B70|x4)&B80;f=e1>>7;m1=e1-f;c=N1&m1;hc+=(c&B60)+f;x4=fb((x4+(c&B1F)).to_bytes(n,L).translate(TR),L)
  e2=((x4&B7F)+B70|x4)&B80;f=e2>>7;m2=e2-f;c=N2&m2;hc+=(c&B60)+f;x4=fb((x4+(c&B1F)).to_bytes(n,L).translate(TRL),L)
  N0^=(N0^N2)&m1
  N1^=(N1^N3)&m1
  N2^=(N2^N4)&m1
  N3^=(N3^N5)&m1
  N4^=(N4^N6)&m1
  m0^=m1^m2
  N0^=(N0^N1)&m0
  N1^=(N1^N2)&m0
  N2^=(N2^N3)&m0
  N3^=(N3^N4)&m0
  hs+=(hc>>5)&B07;dr+=hc&B1F
  nd=((x0+B7D)|(x1+B7D)|(x2+B7D)|(x3+B7D)|(x4+B7D))&B80;xd&=nd-(nd>>7)
  e=(xd+B70)&B80;f=e>>7;c=N0&(e-f);dr+=f;hc=c&B60;xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TD),L)
  e=(xd+B70)&B80;f=e>>7;c=N1&(e-f);dr+=f;hc+=c&B60;xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TD),L)
  e=(xd+B70)&B80;f=e>>7;c=N2&(e-f);dr+=f;hc+=c&B60;xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TD),L)
  e=(xd+B70)&B80;f=e>>7;c=N3&(e-f);dr+=f;hs+=(hc>>5)+((c&B60)>>5);xd=fb((xd+(c&B1F)).to_bytes(n,L).translate(TDL),L)
  dk=xd<<4;ob=Db;orc=rcb;Db=(fb(Db,L)+dr).to_bytes(n,L)
  P=fb(b"".join(((x0|dk).to_bytes(n,L),(x1|dk).to_bytes(n,L),(x2|dk).to_bytes(n,L),(x3|dk).to_bytes(n,L),(x4|dk).to_bytes(n,L))).translate(TP),L)
  p0=P&FF;p1=(P>>n8)&FF;p2=(P>>2*n8)&FF;p3=(P>>3*n8)&FF;p4=P>>4*n8
  bad=(p0|p1|p2|p3|p4|(dr+B73))&B80
  if q>121:
   i=Db.translate(KEEP[q+12:q+268])
   if b"\2" in i: bad|=(fb(i,L)<<6)&B80
  nb=bad.bit_count();g=B80^bad;g-=g>>7
  a0+=p0&g;a1+=p1&g;a2+=p2&g;a3+=p3&g;a4+=p4&g;bias+=n-nb
  b=0;M=E&g
  while M:
   y=M&B01
   if y:
    xb[b]+=y.bit_count();y=(y<<7)-y;a=ex[b]
    a[0]+=p0&y;a[1]+=p1&y;a[2]+=p2&y;a[3]+=p3&y;a[4]+=p4&y
   M=(M&BFE)>>1;b+=1
  rc=rc+hs-BC-dr;rcb=rc.to_bytes(n,L)
  if nb: Db,rcb=sub(shoes,q,bad.to_bytes(n,L),ob,orc,Db,rcb,E.to_bytes(n,L),nb,w,sx,sb)
  total+=n;r+=1
  if r==15 or r==30: flush(w,sx,sb)
  if r>11:
   i=Db.translate(KEEP[q+12:q+268]);c=i.count(1)
   if c<n:
    i=i.translate(ONLY);shoes=list(compress(shoes,i));Db=bytes(compress(Db,i));rcb=bytes(compress(rcb,i));n=c
 flush(w,sx,sb)
 for s,a in enumerate((a0,a1,a2,a3,a4)):
  e=hsum(a)-4*bias
  for b in range(8):
   if xb[b]: e+=(hsum(ex[b][s])-4*xb[b])<<b
  w[s]+=5*e
 return total,w
ONLY=b"\0\1"+bytes(254)

def simulate(rounds,seed):
 w=[0]*5;played=0;step=rounds//100 if rounds>1000 else 0;mark=step;sh=None
 while played<rounds:
  left=rounds-played;n=int((left-left**.5)/22.61)
  if n<48: n=0
  if n>8192: n=8192
  k=n or min(left//21+1,64)
  if n<8192 and n: k=n+16
  shoes=[]
  s=seed
  while k:
   m=min(k,2048)
   if sh is None or sh.S<m: sh=Shuffler(m)
   elif sh.S>m: sh=sh.cut(m)
   shoes+=sh.deal(s);s=s+m*NS&M;k-=m
  if n:
   BASE[0]=shoes;BASE[1]=seed
   z=play(shoes[:n])
   if z and played+z[0]<=rounds:
    played+=z[0];e=z[1];w=[a+b for a,b in zip(w,e)]
    seed=seed+n*NS&M;shoes=shoes[n:]
  if n<8192 or not z:
   for x in shoes:
    if played>=rounds: break
    played+=tail(x,seed,rounds-played,w);seed=seed+NS&M
    while step and mark<=played: sys.stderr.write(f"\tProgress: {mark*100//rounds}%\r");mark+=step
  while step and mark<=played: sys.stderr.write(f"\tProgress: {mark*100//rounds}%\r");mark+=step
  sys.stderr.flush()
 return w
