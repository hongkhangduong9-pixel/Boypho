# Dựng lại model xe + nhân vật bằng Blender dạng thư viện:
#   Python 3.11:  pip install "bpy==4.5.*"   rồi   python build.py [tên...]
# Tên: bike_hacma bike_tiachop bike_hovang police_bike boy boy_ragdoll (bỏ trống = tất cả)
# Chữ trên xe/áo dùng bold.ttf nếu bạn đặt cạnh file này (bản đã giao dùng Montserrat Black), không có thì dùng phông mặc định.
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import lib
import vehicles  # phải import trước people (khai báo thêm màu)
import people

RIDERS = os.path.dirname(HERE)


def police():
    M = lib.Model()
    vehicles.police_parts(M)
    people.officer(M)
    return M


JOBS = {"bike_hacma": vehicles.bike_hacma, "bike_tiachop": vehicles.bike_tiachop, "bike_hovang": vehicles.bike_hovang,
        "police_bike": police, "boy": people.boy, "boy_ragdoll": people.boy_ragdoll}

for name in (sys.argv[1:] or list(JOBS)):
    folder = os.path.dirname(RIDERS) if name == "police_bike" else RIDERS
    JOBS[name]().export(os.path.join(folder, name + ".glb"))
