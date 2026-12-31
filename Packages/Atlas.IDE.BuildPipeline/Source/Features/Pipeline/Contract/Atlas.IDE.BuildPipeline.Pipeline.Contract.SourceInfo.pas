/// <summary>Verträge der Include-Datei mit dem Quelltextstand (#2628, #532): Werte, Einstellungen und Zugriffe.
/// </summary>
/// <remarks>Die Shell liefert Einstellungen, Stand und Projektoptionen,
/// Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfoDisk die Platte; der Teilnehmer an den Compile-Ereignissen
/// (Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo) schreibt damit die Datei vor dem Bauen.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  /// <summary>Stand des Quelltexts, aus der Projekt-Zusammenfassung zusammengesetzt.</summary>
  TAtlasSourceInfoValues = record
    /// <summary>"git", "svn" oder '' (keine Versionsverwaltung).</summary>
    Vcs: string;
    /// <summary>Git: kurzer Commit; SVN: Revision; sonst ''.</summary>
    Commit: string;
    Branch: string;
    /// <summary>Es gibt geänderte oder neue Dateien.</summary>
    Dirty: Boolean;
    /// <summary>Zeitpunkt des Builds, fertig formatiert.</summary>
    Date: string;
    Configuration: string;
    Platform: string;
  end;

  TAtlasSourceInfoSettings = record
    /// <summary>build.sourceInfo.</summary>
    Enabled: Boolean;
    /// <summary>build.sourceInfo.file; '' = Vorgabe.</summary>
    FileName: string;
    /// <summary>build.sourceInfo.versionKey; '' = nicht setzen.</summary>
    VersionKey: string;
    /// <summary>build.sourceInfo.incrementBuild.</summary>
    Increment: Boolean;
  end;

  TAtlasSourceInfoSettingsFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasSourceInfoSettings;
  /// <summary>Stand für AProject; False, wenn er nicht zu bestimmen ist (kein Eintrag, kein Build davon).</summary>
  TAtlasSourceInfoValuesFunc = reference to function(const AProject: TAtlasCompileProject;
    out AValues: TAtlasSourceInfoValues): Boolean;
  TAtlasSourceInfoReadFileFunc = reference to function(const AFileName: string): string;
  TAtlasSourceInfoWriteFileProc = reference to procedure(const AFileName, AText: string);
  TAtlasSourceInfoReadOptionFunc = reference to function(const AProject, AName: string): string;
  TAtlasSourceInfoWriteOptionProc = reference to procedure(const AProject, AName, AValue: string);

  /// <summary>Platte und Projektoptionen, von der IDE-Schicht hereingereicht.</summary>
  TAtlasSourceInfoIo = record
    /// <summary>Inhalt der Datei; '' ohne.</summary>
    ReadFile: TAtlasSourceInfoReadFileFunc;
    WriteFile: TAtlasSourceInfoWriteFileProc;
    /// <summary>Option (VerInfo_Keys, VerInfo_Build) der aktiven Konfiguration; '' ohne.</summary>
    ReadOption: TAtlasSourceInfoReadOptionFunc;
    WriteOption: TAtlasSourceInfoWriteOptionProc;
  end;

  /// <summary>Include-Datei auf der Platte.</summary>
  IAtlasSourceInfoDisk = interface
    ['{EE3F50D9-0783-40B9-9AB0-ED06AFBADD10}']
    /// <summary>Inhalt von AFileName; '' ohne Datei oder nicht lesbar.</summary>
    function ReadFile(const AFileName: string): string;
    /// <summary>AText in AFileName schreiben (Ordner wird angelegt); Fehler gehen als Ausnahme weiter.</summary>
    procedure WriteFile(const AFileName, AText: string);
  end;

  /// <summary>Datei und Text der Include-Datei für den Befehl „BuildInfo.inc anlegen“.</summary>
  IAtlasSourceInfoFile = interface
    ['{359BDB05-8982-4422-BFC5-FF479B2F23B7}']
    /// <summary>Pfad der Datei: ASetting (relativ zum Ordner des Projekts oder vollständig), leer = Vorgabe.
    /// </summary>
    function FileNameFor(const AProject, ASetting: string): string;
    /// <summary>Inhalt der Include-Datei für AValues.</summary>
    function Text(const AValues: TAtlasSourceInfoValues): string;
  end;

implementation

end.
