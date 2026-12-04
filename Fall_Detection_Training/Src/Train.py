"""
Script huấn luyện mạng FallLSTM (38 -> 64 -> 32 -> 1):
- Tích hợp 6 cơ chế giám sát: ModelCheckpoint, BackupAndRestore, CSVLogger, LR Scheduler, TerminateOnNaN, TensorBoard
- Xuất trọn bộ kết quả đánh giá vào Runs/:
  + Training_History.png (Train/Val Accuracy & Loss)
  + Validation_Metrics.png (Val F1-Score & Recall)
  + Confusion_Matrix.png
  + ROC_PR_Curves.png
  + Classification_Report.txt
"""

import csv
import random
import numpy as np
import torch
import torch.nn as nn
from torch.utils.data import DataLoader, TensorDataset
import matplotlib.pyplot as plt
from sklearn.metrics import (
    accuracy_score,
    auc,
    classification_report,
    confusion_matrix,
    f1_score,
    precision_recall_curve,
    precision_score,
    recall_score,
    roc_curve,
)

from Fall_Detection_Training.Config.Config import (
    BATCH_SIZE,
    EPOCHS,
    FALL_PROB_THRESH,
    LEARNING_RATE,
    MODELS_DIR,
    NUM_FEATURES,
    PROCESSED_DIR,
    RANDOM_SEED,
    RUNS_DIR,
    SEQ_LEN,
)
from Fall_Detection_Training.Src.Model import FallLSTM


def Set_Seed(seed=RANDOM_SEED):
    """Cố định hạt giống ngẫu nhiên để tái lập kết quả."""
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    if torch.cuda.is_available():
        torch.cuda.manual_seed_all(seed)


def Load_Data():
    """Nạp dữ liệu .npy từ Data/Processed/, tự sinh dữ liệu mẫu nếu chưa có file thật."""
    x_train_path = PROCESSED_DIR / "X_train.npy"
    if x_train_path.exists():
        X_train = np.load(PROCESSED_DIR / "X_train.npy")
        y_train = np.load(PROCESSED_DIR / "y_train.npy")
        X_val = np.load(PROCESSED_DIR / "X_val.npy")
        y_val = np.load(PROCESSED_DIR / "y_val.npy")
        is_demo = False
    else:
        print("[CẢNH BÁO] Chưa có file .npy trong Data/Processed/ -> Chạy thử với dữ liệu giả lập!")
        rng = np.random.default_rng(RANDOM_SEED)
        X_train = rng.normal(0, 0.5, size=(400, SEQ_LEN, NUM_FEATURES)).astype(np.float32)
        y_train = rng.integers(0, 2, size=(400,)).astype(np.float32)
        X_train[y_train == 1, :, 34:] += 1.2

        X_val = rng.normal(0, 0.5, size=(100, SEQ_LEN, NUM_FEATURES)).astype(np.float32)
        y_val = rng.integers(0, 2, size=(100,)).astype(np.float32)
        X_val[y_val == 1, :, 34:] += 1.2
        is_demo = True

    train_ds = TensorDataset(torch.from_numpy(X_train), torch.from_numpy(y_train))
    val_ds = TensorDataset(torch.from_numpy(X_val), torch.from_numpy(y_val))

    train_loader = DataLoader(train_ds, batch_size=BATCH_SIZE, shuffle=True)
    val_loader = DataLoader(val_ds, batch_size=BATCH_SIZE, shuffle=False)
    return train_loader, val_loader, y_train, is_demo


def Evaluate_Model(model, loader, criterion, device, prob_thresh=FALL_PROB_THRESH):
    """Đánh giá mô hình trên tập Validation."""
    model.eval()
    total_loss = 0.0
    all_probs = []
    all_targets = []

    with torch.no_grad():
        for x_batch, y_batch in loader:
            x_batch = x_batch.to(device)
            y_batch = y_batch.to(device).unsqueeze(1)

            logits = model(x_batch)
            loss = criterion(logits, y_batch)
            total_loss += loss.item() * x_batch.size(0)

            probs = torch.sigmoid(logits).squeeze(1).cpu().numpy()
            all_probs.extend(probs)
            all_targets.extend(y_batch.squeeze(1).cpu().numpy())

    avg_loss = total_loss / len(loader.dataset)
    y_true = np.array(all_targets, dtype=np.int32)
    y_prob = np.array(all_probs, dtype=np.float32)
    y_pred = (y_prob >= prob_thresh).astype(np.int32)

    metrics = {
        "loss": avg_loss,
        "acc": accuracy_score(y_true, y_pred),
        "precision": precision_score(y_true, y_pred, zero_division=0),
        "recall": recall_score(y_true, y_pred, zero_division=0),
        "f1": f1_score(y_true, y_pred, zero_division=0),
    }
    return metrics, y_true, y_prob, y_pred


def Plot_Training_History(history, output_dir):
    """Vẽ biểu đồ lịch sử huấn luyện: Train/Val Accuracy & Train/Val Loss."""
    epochs_range = range(1, len(history["train_loss"]) + 1)
    fig, axes = plt.subplots(1, 2, figsize=(12, 5))

    # Biểu đồ 1: Độ chính xác (Accuracy)
    axes[0].plot(epochs_range, history["train_acc"], label="Train Accuracy")
    axes[0].plot(epochs_range, history["val_acc"], label="Validation Accuracy")
    axes[0].set_title("Độ chính xác qua các epoch")
    axes[0].set_xlabel("Epoch")
    axes[0].set_ylabel("Accuracy")
    axes[0].legend()
    axes[0].grid(True, linestyle="--", alpha=0.6)

    # Biểu đồ 2: Hàm mất mát (Loss)
    axes[1].plot(epochs_range, history["train_loss"], label="Train Loss")
    axes[1].plot(epochs_range, history["val_loss"], label="Validation Loss")
    axes[1].set_title("Loss qua các epoch")
    axes[1].set_xlabel("Epoch")
    axes[1].set_ylabel("Loss")
    axes[1].legend()
    axes[1].grid(True, linestyle="--", alpha=0.6)

    fig.tight_layout()
    fig.savefig(output_dir / "Training_History.png", dpi=150)
    plt.close(fig)


def Save_Evaluation_Artifacts(history, y_true, y_prob, y_pred, out_dir):
    """Xuất toàn bộ báo cáo và biểu đồ đánh giá sau khi huấn luyện xong."""
    # 1. Biểu đồ lịch sử Train/Val Accuracy & Loss
    Plot_Training_History(history, out_dir)

    # 2. Classification Report (.txt + in ra terminal)
    report_str = classification_report(
        y_true, y_pred, target_names=["Normal (0)", "Fall (1)"], digits=4, zero_division=0
    )
    print("\n================ CLASSIFICATION REPORT ================")
    print(report_str)
    with open(out_dir / "Classification_Report.txt", "w", encoding="utf-8") as f:
        f.write(report_str)

    # 3. Confusion Matrix (.png)
    cm = confusion_matrix(y_true, y_pred, labels=[0, 1])
    fig, ax = plt.subplots(figsize=(5, 4))
    im = ax.imshow(cm, cmap="Blues")
    ax.set_xticks([0, 1], labels=["Normal (0)", "Fall (1)"])
    ax.set_yticks([0, 1], labels=["Normal (0)", "Fall (1)"])
    ax.set_xlabel("Predicted Label")
    ax.set_ylabel("True Label")
    ax.set_title(f"Confusion Matrix (Thresh = {FALL_PROB_THRESH})")
    for i in range(2):
        for j in range(2):
            color = "white" if cm[i, j] > cm.max() / 2 else "black"
            ax.text(j, i, str(cm[i, j]), ha="center", va="center", color=color, fontsize=13, fontweight="bold")
    fig.colorbar(im, ax=ax)
    fig.tight_layout()
    fig.savefig(out_dir / "Confusion_Matrix.png", dpi=150)
    plt.close(fig)

    # 4. Biểu đồ Validation F1 & Recall (quan trọng để chống bỏ sót ca ngã)
    epochs_range = range(1, len(history["val_f1"]) + 1)
    fig, ax = plt.subplots(figsize=(7, 4))
    ax.plot(epochs_range, history["val_f1"], label="Val F1-Score")
    ax.plot(epochs_range, history["val_recall"], label="Val Recall (Fall)")
    ax.set_title("Validation F1-Score & Recall qua các epoch")
    ax.set_xlabel("Epoch")
    ax.set_ylabel("Score")
    ax.legend()
    ax.grid(True, linestyle="--", alpha=0.6)
    fig.tight_layout()
    fig.savefig(out_dir / "Validation_Metrics.png", dpi=150)
    plt.close(fig)

    # 5. ROC & Precision-Recall Curves (.png)
    fpr, tpr, _ = roc_curve(y_true, y_prob)
    roc_auc = auc(fpr, tpr)
    prec_curve, rec_curve, _ = precision_recall_curve(y_true, y_prob)
    pr_auc = auc(rec_curve, prec_curve)

    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(11, 4))
    ax1.plot(fpr, tpr, label=f"ROC AUC = {roc_auc:.4f}")
    ax1.plot([0, 1], [0, 1], "k--", alpha=0.4)
    ax1.set_title("ROC Curve")
    ax1.set_xlabel("False Positive Rate")
    ax1.set_ylabel("True Positive Rate (Recall)")
    ax1.legend()
    ax1.grid(True, linestyle="--", alpha=0.6)

    ax2.plot(rec_curve, prec_curve, label=f"PR AUC = {pr_auc:.4f}")
    ax2.set_title("Precision-Recall Curve")
    ax2.set_xlabel("Recall")
    ax2.set_ylabel("Precision")
    ax2.legend()
    ax2.grid(True, linestyle="--", alpha=0.6)

    fig.tight_layout()
    fig.savefig(out_dir / "ROC_PR_Curves.png", dpi=150)
    plt.close(fig)
    print(f"[INFO] Đã lưu toàn bộ biểu đồ & báo cáo tại: {out_dir}")


def Train_Model(resume=False):
    Set_Seed()
    MODELS_DIR.mkdir(parents=True, exist_ok=True)
    RUNS_DIR.mkdir(parents=True, exist_ok=True)

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    print(f"[INFO] Thiết bị huấn luyện: {device}")

    train_loader, val_loader, y_train_arr, is_demo = Load_Data()
    total_epochs = 10 if is_demo else EPOCHS

    model = FallLSTM().to(device)

    # Cân bằng trọng số phạt nếu lớp Normal nhiều hơn lớp Fall
    n_pos = float(np.sum(y_train_arr == 1))
    n_neg = float(np.sum(y_train_arr == 0))
    pos_weight = torch.tensor([max(n_neg / max(n_pos, 1.0), 1.0)], device=device)
    criterion = nn.BCEWithLogitsLoss(pos_weight=pos_weight)

    optimizer = torch.optim.AdamW(model.parameters(), lr=LEARNING_RATE, weight_decay=1e-4)

    # Callback 1: LearningRateScheduler
    scheduler = torch.optim.lr_scheduler.ReduceLROnPlateau(
        optimizer, mode="max", factor=0.5, patience=5
    )

    # Callback 2: TensorBoard (tự bỏ qua nếu chưa cài)
    tb_writer = None
    try:
        from torch.utils.tensorboard import SummaryWriter
        tb_writer = SummaryWriter(log_dir=str(RUNS_DIR / "tensorboard"))
    except ImportError:
        pass

    best_model_path = MODELS_DIR / "fall_lstm_best.pt"  # Model tốt nhất và dùng để xuất ONNX/RKNN
    backup_ckpt_path = RUNS_DIR / "last_checkpoint.pt"  # Bản sao lưu, lưu toàn bộ trạng thái gần nhất
    csv_log_path = RUNS_DIR / "training_log.csv"

    start_epoch = 1
    best_f1 = -1.0
    no_improve_count = 0
    early_stop_patience = 15

    # Callback 3: BackupAndRestore
    if resume and backup_ckpt_path.exists():
        ckpt = torch.load(backup_ckpt_path, map_location=device)
        model.load_state_dict(ckpt["model_state"])
        optimizer.load_state_dict(ckpt["optimizer_state"])
        start_epoch = ckpt["epoch"] + 1
        best_f1 = ckpt["best_f1"]
        print(f"[RESUME] Khôi phục huấn luyện từ Epoch {start_epoch} (Best F1 = {best_f1:.4f})")

    # Callback 4: CSVLogger
    csv_file = open(csv_log_path, "w" if start_epoch == 1 else "a", newline="", encoding="utf-8")
    csv_writer = csv.writer(csv_file)
    if start_epoch == 1:
        csv_writer.writerow(["epoch", "train_loss", "train_acc", "val_loss", "val_acc", "precision", "recall", "f1", "lr"])

    history = {
        "train_loss": [],
        "train_acc": [],
        "val_loss": [],
        "val_acc": [],
        "val_f1": [],
        "val_recall": [],
    }

    for epoch in range(start_epoch, total_epochs + 1):
        model.train()
        running_loss = 0.0
        correct_train = 0
        nan_detected = False

        for x_batch, y_batch in train_loader:
            x_batch = x_batch.to(device)
            y_batch = y_batch.to(device).unsqueeze(1)

            optimizer.zero_grad()
            logits = model(x_batch)
            loss = criterion(logits, y_batch)

            # Callback 5: TerminateOnNaN
            if torch.isnan(loss) or torch.isinf(loss):
                print(f"[KHẨN CẤP] Phát hiện Loss NaN/Inf tại Epoch {epoch}! Dừng ngay.")
                nan_detected = True
                break

            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), max_norm=1.0)
            optimizer.step()

            running_loss += loss.item() * x_batch.size(0)
            preds = (torch.sigmoid(logits) >= FALL_PROB_THRESH).float()
            correct_train += (preds == y_batch).sum().item()

        if nan_detected:
            break

        train_loss = running_loss / len(train_loader.dataset)
        train_acc = correct_train / len(train_loader.dataset)
        val_metrics, _, _, _ = Evaluate_Model(model, val_loader, criterion, device)
        current_lr = optimizer.param_groups[0]["lr"]

        scheduler.step(val_metrics["f1"])

        history["train_loss"].append(train_loss)
        history["train_acc"].append(train_acc)
        history["val_loss"].append(val_metrics["loss"])
        history["val_acc"].append(val_metrics["acc"])
        history["val_f1"].append(val_metrics["f1"])
        history["val_recall"].append(val_metrics["recall"])

        csv_writer.writerow([
            epoch,
            round(train_loss, 5),
            round(train_acc, 4),
            round(val_metrics["loss"], 5),
            round(val_metrics["acc"], 4),
            round(val_metrics["precision"], 4),
            round(val_metrics["recall"], 4),
            round(val_metrics["f1"], 4),
            current_lr,
        ])
        csv_file.flush()

        if tb_writer is not None:
            tb_writer.add_scalars("Loss", {"train": train_loss, "val": val_metrics["loss"]}, epoch)
            tb_writer.add_scalars("Accuracy", {"train": train_acc, "val": val_metrics["acc"]}, epoch)
            tb_writer.add_scalar("Metrics/Val_F1", val_metrics["f1"], epoch)

        print(
            f"Epoch [{epoch:03d}/{total_epochs:03d}] | "
            f"Loss: {train_loss:.4f}/{val_metrics['loss']:.4f} | "
            f"Acc: {train_acc:.3f}/{val_metrics['acc']:.3f} | "
            f"P: {val_metrics['precision']:.3f} | R: {val_metrics['recall']:.3f} | "
            f"F1: {val_metrics['f1']:.3f}"
        )

        # Callback 6: ModelCheckpoint
        if val_metrics["f1"] > best_f1:
            best_f1 = val_metrics["f1"]
            no_improve_count = 0
            torch.save(model.state_dict(), best_model_path)
            print(f"  --> [CHECKPOINT] Đã lưu model tốt nhất mới (Val F1 = {best_f1:.4f})")
        else:
            no_improve_count += 1

        # Backup trạng thái mỗi epoch
        torch.save(
            {
                "epoch": epoch,
                "model_state": model.state_dict(),
                "optimizer_state": optimizer.state_dict(),
                "best_f1": best_f1,
            },
            backup_ckpt_path,
        )

        if no_improve_count >= early_stop_patience:
            print(f"[EARLY STOPPING] Val F1 không cải thiện sau {early_stop_patience} epoch. Dừng sớm.")
            break

    csv_file.close()
    if tb_writer is not None:
        tb_writer.close()

    if best_model_path.exists():
        model.load_state_dict(torch.load(best_model_path, map_location=device))
    _, y_true, y_prob, y_pred = Evaluate_Model(model, val_loader, criterion, device)
    Save_Evaluation_Artifacts(history, y_true, y_prob, y_pred, RUNS_DIR)


if __name__ == "__main__":
    Train_Model(resume=False)