"""Turns the photo based backdrop (make_outdoor_backdrop.py, 1280x720) into the flat painted look:
mean shift + 10 colour k-means on the mountains, sky stays a smooth gradient. Usage: stylize_backdrop.py in.png out.png"""
import cv2, numpy as np, sys
img = cv2.resize(cv2.imread(sys.argv[1]), (1280, 720))
s = cv2.pyrMeanShiftFiltering(cv2.resize(img, (640, 360), interpolation=cv2.INTER_AREA), 12, 22)
Z = s.reshape(-1, 3).astype(np.float32)
_, lab, cen = cv2.kmeans(Z, 10, None, (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.5), 3, cv2.KMEANS_PP_CENTERS)
q = cv2.medianBlur(cen[lab.flatten()].reshape(s.shape).astype(np.uint8), 5)
q = cv2.resize(q, (1280, 720), interpolation=cv2.INTER_CUBIC)
f = img.astype(np.float32)
m = cv2.GaussianBlur(((f[..., 0] - f[..., 2]) < 45).astype(np.float32), (0, 0), 3)[..., None]   # not blue sky
cv2.imwrite(sys.argv[2], (q * m + img * (1 - m)).astype(np.uint8))
