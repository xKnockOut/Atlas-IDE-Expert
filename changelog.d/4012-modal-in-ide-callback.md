### Neu
- Prüfregel `modal-in-ide-callback` (Gruppe „Packages und Tests“, Warnung): modaler Dialog (`ShowModal`, `MessageDlg`, `ShowMessage`, `TTaskDialog.Execute`, `Application.MessageBox`, `InputQuery`, `InputBox`) oder `Application.ProcessMessages` mitten in einem IDE-Ereignis (`BeforeCompile`, `AfterCompile`, `FileNotification`, Compile-, Debugger-, Modul- und Editor-Notifier). Die Regel folgt Aufrufen über den Index auch in andere Units bis `maxDepth` Ebenen, nur bei genau einem Ziel, und meldet am Aufruf im Ereignis mit der ganzen Kette; was an `TAtlasMainThread.Queue` und andere `deferrers` geht, bleibt still. Optionen `callbacks`, `modalCalls`, `deferrers`, `maxDepth` (#4012)

### Tests
- DUnitX-Tests für `modal-in-ide-callback`: direkter Aufruf, Kette über zwei Units, Tiefe, Aufschub über `Queue` und Ereignis-Zuweisung, virtuelle Aufrufe und Interfaces mit einem bzw. mehreren Zielen, Optionen, der nachgebaute Fall aus #3896 und ein Benchmark (#4012)
