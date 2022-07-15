package aidl.A1;

import A2.IBar;
import services.A3.IBaz;

interface IFoo {
    IBar[] getBars();
    IBaz   getBaz();
}
