/// <summary>Einen Patch in den Staging-Bereich aufnehmen (nur Git).</summary>
/// <remarks>
/// „Block stagen“ (#898), ohne VCL und Open Tools API: IAtlasVcsStaging nimmt einen vereinigten Diff in den Index
/// auf, ohne die Datei im Arbeitsverzeichnis anzufassen. SVN kennt keinen Staging-Bereich und bietet die
/// Schnittstelle nicht an.</remarks>
unit Atlas.VersionControl.Repository.Contract.Staging;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Wie git eine Datei im Staging-Bereich ablegt, wenn „git add“ sie aufnimmt. StagePatch wandelt nichts um:
  /// Wer den Patch rechnet, muss sich danach richten.</summary>
  TAtlasVcsStagedForm = record
    /// <summary>Immer UTF-8, gleich in welcher Kodierung sie auf der Platte steht (Attribut
    /// working-tree-encoding).</summary>
    Utf8: Boolean;
    /// <summary>Zeilenenden immer LF (Attribute text und eol, core.autocrlf).</summary>
    LineFeeds: Boolean;
  end;

  /// <summary>Staging-Bereich von Git (#898). Nur Git bietet diese Schnittstelle zusätzlich zu IAtlasVersionControl
  /// (Supports). StagedContent, StagedForm und StagePatch starten einen Prozess: nur aus einem Hintergrund-Thread
  /// aufrufen, mit Zeitlimit.</summary>
  IAtlasVcsStaging = interface
    ['{5A7C2E93-1D48-4B6F-8E35-C9F1A04B7D62}']
    /// <summary>Inhalt von AFileName (vollständiger Pfad) im Staging-Bereich; Failed, wenn die Datei dort nicht
    /// steht.</summary>
    function StagedContent(const AFileName: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <summary>Wie git AFileName (vollständiger Pfad) im Staging-Bereich ablegt; beides False, wenn git nicht
    /// antwortet.</summary>
    function StagedForm(const AFileName: string): TAtlasVcsStagedForm;
    /// <summary>Nimmt APatch in den Index auf (git apply --cached). APatch ist ein vereinigter Diff gegenüber
    /// StagedContent mit Pfaden relativ zur Wurzel ("a/src/Main.pas") und in der Kodierung der Datei. Passt er
    /// nicht, Failed; der Index bleibt dann ganz unverändert.</summary>
    function StagePatch(const APatch: TBytes): TAtlasVcsOutcome;
    /// <summary>Ändert sich, sobald jemand etwas in den Staging-Bereich aufnimmt oder daraus entfernt. Liest nur den
    /// Zeitstempel des Index, ohne Prozess; IAtlasVersionControl.ChangeMarker enthält ihn nicht.</summary>
    function StagingMarker: string;
  end;

implementation

end.
