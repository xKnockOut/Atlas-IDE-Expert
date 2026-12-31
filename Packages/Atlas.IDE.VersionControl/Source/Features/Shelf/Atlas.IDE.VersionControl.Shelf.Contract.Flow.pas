/// <summary>Vertrag der Abläufe des Beiseitelegens: Zugänge, Ergebnis und Ablauf (#898).</summary>
unit Atlas.IDE.VersionControl.Shelf.Contract.Flow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Was ein Ablauf dem Benutzer zu sagen hat.</summary>
  TAtlasShelfNoticeKind = (
    /// <summary>Nichts.</summary>
    None,
    /// <summary>Der Block liegt in der Ablage.</summary>
    Taken,
    /// <summary>Der Block lässt sich nicht speichern und bleibt im Quelltext.</summary>
    NotStored,
    /// <summary>Der Eintrag lässt sich nicht löschen.</summary>
    NotRemoved,
    /// <summary>Der Name lässt sich nicht speichern.</summary>
    NotRenamed,
    /// <summary>Der Eintrag lässt sich nicht zurückholen.</summary>
    NotUndone,
    /// <summary>Die Datei gibt es nicht mehr.</summary>
    FileMissing,
    /// <summary>Die Stelle hat sich geändert; der Vergleich ist offen.</summary>
    Conflict,
    /// <summary>Der Editor nimmt die Änderung nicht an; der Grund steht in Error.</summary>
    EditFailed,
    /// <summary>Der Block steht wieder im Quelltext, ab Line.</summary>
    Applied,
    /// <summary>Die Datei lässt sich nicht öffnen.</summary>
    NotShown);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis eines Ablaufs; die Worte dazu findet das Fenster.</summary>
  TAtlasShelfNotice = record
    /// <summary>Worum es geht.</summary>
    Kind: TAtlasShelfNoticeKind;
    /// <summary>Betroffener Eintrag; leer bei Undo.</summary>
    Entry: TAtlasShelfEntry;
    /// <summary>Zeile (ab 1), an der der Block jetzt steht; nur bei Applied.</summary>
    Line: Integer;
    /// <summary>Meldung des Editors; nur bei EditFailed.</summary>
    Error: string;
  end;

  /// <summary>Setzt AEdit in AFileName ein (ein Rückgängig-Schritt); '' oder die Meldung, warum nicht.</summary>
  TAtlasShelfEditFunc = reference to function(const AFileName: string; const AEdit: TAtlasLineEdit): string;

  /// <summary>Fragt den Namen eines Blocks ab; AName ist die Vorgabe und das Ergebnis. False bei Abbruch.</summary>
  TAtlasShelfAskFunc = reference to function(var AName: string): Boolean;

  /// <summary>Jetziger Text von AFileName: Puffer, sonst Platte; False, wenn es die Datei nicht gibt.</summary>
  TAtlasShelfTextFunc = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Was das Beiseitelegen von außen braucht.</summary>
  TAtlasShelfServices = record
    /// <summary>Ablage der geöffneten Projektgruppe.</summary>
    Store: IAtlasShelfStore;
    /// <summary>Jetziger Text einer Datei.</summary>
    CurrentText: TAtlasShelfTextFunc;
    /// <summary>Methode um die Zeile (ab 1) einer Datei; '' außerhalb.</summary>
    MethodAt: TFunc<string, Integer, string>;
    /// <summary>Holt im Hintergrund die Kennung des Stands zu einer Datei und ihrer Vergleichsbasis.</summary>
    LoadRevision: TProc<string, string, TProc<string>>;
    /// <summary>Textänderung im Editor.</summary>
    ApplyEdit: TAtlasShelfEditFunc;
    /// <summary>Zeigt die Zeile (ab 1) einer Datei im Editor; False, wenn das nicht geht.</summary>
    ShowPlace: TFunc<string, Integer, Boolean>;
    /// <summary>Zeigt zu einer Datei zwei Texte als Zeilenvergleich: Datei, jetzt im Quelltext, beiseitegelegt.
    /// </summary>
    Compare: TProc<string, string, string>;
    /// <summary>Fragt den Namen ab.</summary>
    Ask: TAtlasShelfAskFunc;
    /// <summary>Eine Nachricht in der Meldungsansicht.</summary>
    Tell: TProc<TAtlasShelfNotice>;
  end;

  /// <summary>Abläufe des Beiseitelegens. Nur im Hauptthread.</summary>
  IAtlasShelfFlow = interface
    ['{A95C2E17-4F6B-4D83-9B0E-61D7C8F3250A}']
    /// <summary>Legt AHunk aus AFileName (Vergleichsbasis ABase) ab und setzt ihn mit ARevert zurück; AChanged meldet
    /// jede Änderung der Liste. False, wenn der Block im Quelltext bleibt.</summary>
    function Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk; const ARevert: TFunc<Boolean>;
      const AChanged: TProc): Boolean;
    /// <summary>Setzt AEntry wieder in den Quelltext ein.</summary>
    function Apply(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <summary>Zeigt die Stelle von AEntry im Editor.</summary>
    function ShowPlace(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <summary>Fragt nach einem Namen für AEntry.</summary>
    function Rename(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <summary>Löscht AEntry; Undo holt ihn zurück.</summary>
    function Discard(const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
    /// <summary>Holt den zuletzt entfernten Eintrag zurück.</summary>
    function Undo: TAtlasShelfNotice;
  end;

implementation

end.
