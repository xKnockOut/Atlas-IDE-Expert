/// <summary>Umbauten aus der Mehrfachauswahl der Gliederung ausführen.</summary>
/// <remarks>
/// Umbauten aus der Mehrfachauswahl der Gliederung (#2578): Die Gliederung
/// meldet Client-Befehl, Argumente und die gewählten Namen; hier laufen die
/// Abläufe der Code-Aktionen (Mitglied verschieben, Interface bzw. Basisklasse
/// herauslösen, Sicher löschen) mit der Sitzung von Base, der Einstellung für
/// ungeöffnete Dateien und der Meldungsansicht; dazu das Umordnen eines
/// Mitglieds per Ziehen (#2373) mit editor.methodPlacement. Die Shell verbindet so die
/// Features Gliederung und Umbauten, die sich nicht kennen.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.OutlineRefactoring;

interface

/// <summary>Umbauten aus der Mehrfachauswahl der Gliederung (#2578): die Abläufe der Code-Aktionen, die Dialoge mit
/// den gewählten Mitgliedern angehakt.</summary>
procedure RunOutlineRefactoring(const ACommand, AArgumentsJson: string; const ANames: TArray<string>);

implementation

uses
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.Editor.Refactoring.Contract.Commands,
  Atlas.IDE.Editor.Shell.Composition.Refactoring,
  Atlas.IDE.Editor.Refactoring.Providers.Commands;

procedure RunOutlineRefactoring(const ACommand, AArgumentsJson: string; const ANames: TArray<string>);
var
  mHost: TAtlasRefactoringCommandsHost;
  mCommands: IAtlasRefactoringCommands;
begin
  mHost := Default(TAtlasRefactoringCommandsHost);
  mHost.Services := EditorRefactoringServices;
  mHost.Session := TAtlasIdeHost.ActiveSession;
  mHost.Say := TAtlasIdeMessages.Sink();
  mCommands := TAtlasRefactoringCommands.Create(mHost);
  mCommands.RunSelected(ACommand, AArgumentsJson, ANames);
end;

end.
