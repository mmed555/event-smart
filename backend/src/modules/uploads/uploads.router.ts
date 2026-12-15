import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { Router } from "express";
import multer from "multer";
import { AppError } from "../../common/errors.js";
import { authenticate } from "../../common/middleware/authenticate.js";
import { ok } from "../../common/response.js";

export const PUBLIC_IMAGES_DIR = path.resolve(process.cwd(), "uploads", "images");

const ALLOWED_IMAGE_MIME_TO_EXT: Record<string, string> = {
  "image/jpeg": ".jpg",
  "image/png": ".png",
  "image/webp": ".webp",
  "image/gif": ".gif",
};

const imageUpload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 5 * 1024 * 1024, // 5 MB max
  },
});

export const uploadsRouter = Router();

/**
 * Upload a public image (speaker avatar, sponsor logo, event cover).
 * Disallows SVG to prevent stored XSS.
 */
uploadsRouter.post(
  "/images",
  authenticate,
  imageUpload.single("file"),
  async (req, res, next) => {
    try {
      const file = req.file;
      if (!file) {
        throw new AppError(400, "MISSING_FILE", "Image file is required");
      }

      const ext = ALLOWED_IMAGE_MIME_TO_EXT[file.mimetype];
      if (!ext) {
        throw new AppError(
          400,
          "INVALID_IMAGE_TYPE",
          "Only JPG, PNG, WebP, and GIF images are allowed"
        );
      }

      await fs.mkdir(PUBLIC_IMAGES_DIR, { recursive: true });
      const filename = `${crypto.randomUUID()}${ext}`;
      await fs.writeFile(path.join(PUBLIC_IMAGES_DIR, filename), file.buffer);

      const host = req.get("host");
      const publicPath = `/uploads/images/${filename}`;
      const url = host ? `${req.protocol}://${host}${publicPath}` : publicPath;

      res.status(201).json(ok({ url, path: publicPath, filename }));
    } catch (err) {
      next(err);
    }
  }
);
