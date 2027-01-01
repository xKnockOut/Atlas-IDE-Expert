/// <summary>Was die Änderungsmarken im Editor von außen bekommen.</summary>
/// <remarks>
/// Dienste der Änderungsmarken und der Zeilenhistorie (#507): Entscheidungen und Erzeuger des Stands (Providers), die
/// Zugänge von Base (Editor-Elemente, Code-Änderungen, Meldungsansicht), die Ablage „Beiseitegelegt“ und der
/// Atlas-Vergleich. Atlas.IDE.VersionControl.Shell.FeatureServices setzt sie zusammen,
/// Atlas.IDE.VersionControl.Shell.LineComparison ergänzt UnitCompare.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

type
  /// <summary>Legt AHunk aus AFileName (Vergleichsbasis ABase wie in editor.gitGutter.base) beiseite und setzt ihn
  /// danach mit ARevert im Puffer zurück.</summary>
  TAtlasLineShelveProc = reference to procedure(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
    const ARevert: TFunc<Boolean>);

  /// <summary>Ablage „Beiseitegelegt“ (#898) für die Änderungsmarken.</summary>
  TAtlasLineShelf = record
    /// <summary>Gibt es die Ablage gerade (editor.shelveHunks)?</summary>
    Ready: TFunc<Boolean>;
    /// <summary>Block beiseitelegen.</summary>
    Take: TAtlasLineShelveProc;
  end;

  /// <summary>Fenster „Atlas-Vergleich“ (#2055) für Änderungsmarken und Zeilenhistorie.</summary>
  TAtlasLineUnitCompare = record
    /// <summary>Lässt sich die Datei gerade nach Methoden vergleichen (Unit, vcs.structuredDiff)?</summary>
    Ready: TFunc<string, Boolean>;
    /// <summary>Unit im Editor mit dem letzten Commit vergleichen.</summary>
    Editor: TProc;
    /// <summary>Datei vor und nach dem Commit einer Zeile vergleichen.</summary>
    Commit: TProc<TAtlasBlameCommit>;
    /// <summary>Ready für AFileName; False, solange der Vergleich nicht läuft.</summary>
    function Offers(const AFileName: string): Boolean;
  end;

  /// <summary>Was das Hosting der Änderungsmarken von außen bekommt.</summary>
  TAtlasLineChangesServices = record
    /// <summary>Entscheidungen der Marken und der Zeilenhistorie.</summary>
    Plan: IAtlasLineChangesPlan;
    /// <summary>Legt den Stand der beobachteten Datei an; je Start der Marken einen.</summary>
    NewWatch: TAtlasNewLineWatch;
    /// <summary>Gezeichnete Elemente und ihr Ausblenden per .atlas (#628).</summary>
    Elements: IAtlasEditorElements;
    /// <summary>„Zurücksetzen“ in den Puffer (#397).</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>„Beiseitelegen“ (#898).</summary>
    Shelf: TAtlasLineShelf;
    /// <summary>„Nach Methoden vergleichen“ (#2055).</summary>
    UnitCompare: TAtlasLineUnitCompare;
    /// <summary>Befehl „Änderungsmarken vergleichen mit …“ (#898).</summary>
    ChooseBase: TProc;
    /// <summary>Eine Zeile in der Meldungsansicht (etwa, wenn Zurücksetzen scheitert); immer gesetzt.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasLineUnitCompare }

function TAtlasLineUnitCompare.Offers(const AFileName: string): Boolean;
begin
  Result := Assigned(Ready) and Ready(AFileName);
end;

end.
