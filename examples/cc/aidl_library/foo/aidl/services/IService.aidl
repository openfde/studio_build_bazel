package aidl.services;

// Depend on enum from another package
import android.os.Touch;

interface IService {
    Touch[] getTouchList();
}
