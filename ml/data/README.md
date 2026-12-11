`base_train.csv` (optional) lists the original HAM10000 training images so retraining mixes old and new data:

    path,label,group
    /abs/path/ISIC_0024306.jpg,Melanocytic Nevus,HAM_0000550

`label` must equal the class names in class_map.json (e.g. "Melanoma"). `group` = lesion_id (prevents leakage).
Generate it from the notebook: `train[['path','label_name','lesion_id']].rename(...).to_csv('ml/data/base_train.csv', index=False)`.
