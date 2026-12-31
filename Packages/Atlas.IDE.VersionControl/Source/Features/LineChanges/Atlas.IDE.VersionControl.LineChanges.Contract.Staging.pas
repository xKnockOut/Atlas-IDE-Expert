/// <summary>Vertrag der Änderungsmarken: einen Block in den Staging-Bereich aufnehmen.</summary>
/// <remarks>
/// „Block stagen“ (#898) aus Sicht der Änderungsmarken: Inhalt der Datei im Staging-Bereich, seine Marke und das
/// Aufnehmen eines Blocks. Nur Git hat einen Staging-Bereich; unter SVN gibt es keinen Inhalt und keinen Befehl.
/// Umgesetzt in Atlas.IDE.VersionControl.LineChanges.Providers.Staging.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Contract.Staging;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis von IAtlasLineStaging.Stage.</summary>
  TAtlasStageOutcome = (
    /// <summary>Der Block steht im Staging-Bereich.</summary>
    Staged,
    /// <summary>Er stand schon darin.</summary>
    UpToDate,
    /// <summary>Die Kodierung der Datei kennt ein Zeichen des Blocks nicht; nichts geändert.</summary>
    Unencodable,
    /// <summary>Der Staging-Bereich enthält an der Stelle mehr als diesen Block; nichts geändert.</summary>
    Mixed,
    /// <summary>git hat den Block abgelehnt oder die Datei steht nicht im Staging-Bereich; nichts geändert.</summary>
    Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Staging-Bereich für die Änderungsmarken. StagedContent und Stage starten Prozesse und laufen im
  /// Hintergrund, alles andere im Hauptthread.</summary>
  IAtlasLineStaging = interface
    ['{C2D0B7A4-6E15-4F83-9B3A-58D1E7F0A926}']
    /// <summary>Ist „Block stagen“ eingeschaltet (editor.gitStageHunks)?</summary>
    function Enabled: Boolean;
    /// <summary>Marke des Staging-Bereichs von AVcs; ändert sich mit seinem Inhalt, '' ohne.</summary>
    function Marker(const AVcs: IAtlasVersionControl): string;
    /// <summary>Inhalt von AFileName im Staging-Bereich; False, wenn die Datei dort nicht steht oder AVcs keinen
    /// hat.</summary>
    function StagedContent(const AVcs: IAtlasVersionControl; const AFileName: string;
      out AContent: TBytes): Boolean;
    /// <summary>Nimmt aus dem Vergleich ADiff von AFileName nur den Block AChange auf. Der Text im Editor und die Datei
    /// bleiben, wie sie sind.</summary>
    function Stage(const AVcs: IAtlasVersionControl; const AFileName: string; const ADiff: TAtlasLineDiff;
      AChange: Integer): TAtlasStageOutcome;
  end;

implementation

end.
