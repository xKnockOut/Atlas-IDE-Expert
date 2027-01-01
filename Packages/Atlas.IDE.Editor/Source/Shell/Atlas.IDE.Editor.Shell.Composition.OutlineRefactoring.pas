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
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.Editor.Shell.Composition.Refactoring;

procedure RunOutlineRefactoring(const ACommand, AArgumentsJson: string; const ANames: TArray<string>);
begin
  EditorRefactorings(TAtlasIdeMessages.Sink()).RunSelected(ACommand, AArgumentsJson, ANames);
end;

end.
