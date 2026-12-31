/// <summary>Vertrag von „Veraltete Versionszweige auflösen“ zwischen IDE-Seite und Shell: die Dienste als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Veraltete Versionszweige (#574): Vertrag zwischen der IDE-Seite (Hosting) und der Shell. Den Befehl
/// atlas.server.obsoleteBranches beantwortet der Server mit allen Dateien des Projekts, die veraltete Zweige haben,
/// und einem WorkspaceEdit, der sie auflöst; das Plugin liest weder die Projektdatei noch die Quelltexte. Die Vorschau
/// und das Anwenden (ein Rückgängig-Schritt je Datei) übernimmt IAtlasCodeEdits von Base.</remarks>
unit Atlas.IDE.Build.ObsoleteBranches.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits;

const
  /// <summary>Befehl des Servers: veraltete Versionszweige des Projekts mit dem WorkspaceEdit, der sie auflöst.
  /// </summary>
  cAtlasObsoleteBranchesCommand = 'atlas.server.obsoleteBranches';

type
  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone läuft im Hauptthread. False = nicht gestartet.
  /// </summary>
  TAtlasObsoleteRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Projektdatei, deren Zweige aufgelöst werden (das aktive Projekt); '' ohne Projekt.</summary>
  TAtlasObsoleteProject = reference to function: string;

  /// <summary>Was die IDE-Seite von der Shell braucht; setzt die Shell und nimmt es beim Abmelden zurück (Regel 3).
  /// </summary>
  TAtlasObsoleteServices = record
    Run: TAtlasObsoleteRun;
    Project: TAtlasObsoleteProject;
    /// <summary>Änderungen am Code (Vorschau, ein Rückgängig-Schritt je Datei); nil, wenn Base sie nicht anbietet.
    /// </summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>Meldung in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

end.
