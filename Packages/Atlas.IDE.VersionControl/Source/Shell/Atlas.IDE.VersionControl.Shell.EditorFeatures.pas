/// <summary>Alles, was das Modul in den Editor zeichnet, zusammen starten und anhalten: Änderungsmarken, Leiste über
/// erzeugten Dateien, Merge-Konflikte.</summary>
/// <remarks>
/// Teil der Komposition: startet die Änderungsmarken mit ihrer Vergleichsbasis (#507, #898, über
/// TAtlasVcsShellLineComparison), die Leiste über erzeugten Dateien (#3855) und die Anzeige der Merge-Konflikte (#1892)
/// und reicht Einstellungen und Thema an sie weiter. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.EditorFeatures;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Teile des Moduls im Editor.</summary>
  TAtlasVcsShellEditorFeatures = class
  public
    /// <summary>Startet alle Teile über den Dienst AVcs; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService;
      const AMessage: TProc<string>); static;
    /// <summary>Hält alle Teile an; danach zeichnet keiner mehr.</summary>
    class procedure Stop; static;
    /// <summary>Die Einstellungen haben sich geändert.</summary>
    class procedure ApplySettings; static;
    /// <summary>Das Thema der IDE hat gewechselt.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Conflicts.Hosting.Markers,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Bar,
  Atlas.IDE.VersionControl.Shell.ConflictServices,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.LineComparison;

/// <summary>Leiste über erzeugten Dateien (#3855): der Dienst AVcs und die Textänderungen von Base.</summary>
function GeneratedFiles(const AVcs: IAtlasVcsService): TAtlasGeneratedFilesServices;
begin
  Result.Vcs := AVcs;
  Result.CodeEdits := TAtlasVcsFeatureServices.CodeEdits;
end;

{ TAtlasVcsShellEditorFeatures }

class procedure TAtlasVcsShellEditorFeatures.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService;
  const AMessage: TProc<string>);
begin
  TAtlasVcsShellLineComparison.Start(AScope, AVcs, AMessage);
  TAtlasIdeGeneratedFiles.Install(GeneratedFiles(AVcs));
  TAtlasIdeConflicts.Install(ConflictServices(AVcs, AMessage));
end;

class procedure TAtlasVcsShellEditorFeatures.Stop;
begin
  TAtlasIdeConflicts.Uninstall;
  TAtlasVcsShellLineComparison.Stop;
  TAtlasIdeGeneratedFiles.Uninstall;
end;

class procedure TAtlasVcsShellEditorFeatures.ApplySettings;
begin
  TAtlasVcsShellLineComparison.ApplySettings;
  TAtlasIdeGeneratedFiles.ApplySettings;
  TAtlasIdeConflicts.ApplySettings;
end;

class procedure TAtlasVcsShellEditorFeatures.ThemeChanged;
begin
  TAtlasVcsShellLineComparison.ThemeChanged;
  TAtlasIdeGeneratedFiles.ThemeChanged;
  TAtlasIdeConflicts.ThemeChanged;
end;

end.
