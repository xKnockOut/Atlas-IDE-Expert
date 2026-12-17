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
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.IDE.Editor.Refactoring.MoveMemberAction,
  Atlas.IDE.Editor.Refactoring.ExtractInterfaceAction,
  Atlas.IDE.Editor.Refactoring.ExtractSuperclassAction,
  Atlas.IDE.Editor.Refactoring.SafeDeleteAction,
  Atlas.IDE.Editor.Refactoring.ReorderMemberAction;

procedure RunOutlineRefactoring(const ACommand, AArgumentsJson: string; const ANames: TArray<string>);
var
  mSession: TLspSession;
  mPolicy: TAtlasUnopenedPolicy;
  mMessage: TProc<string>;
begin
  mSession := TAtlasIdeHost.ActiveSession;
  mPolicy := TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits);
  mMessage := TAtlasIdeMessages.Sink();
  if ACommand = TAtlasIdeMoveMember.cClientCommand then
  begin
    TAtlasIdeMoveMember.ExecuteWith(mSession, AArgumentsJson, ANames, mPolicy, mMessage);
  end
  else if ACommand = TAtlasIdeExtractInterface.cClientCommand then
  begin
    TAtlasIdeExtractInterface.ExecuteWith(mSession, AArgumentsJson, ANames, mPolicy, mMessage);
  end
  else if ACommand = TAtlasIdeExtractSuperclass.cClientCommand then
  begin
    TAtlasIdeExtractSuperclass.ExecuteWith(mSession, AArgumentsJson, ANames, mPolicy, mMessage);
  end
  else if ACommand = TAtlasIdeSafeDelete.cClientCommand then
  begin
    // Die Argumente tragen schon alle gewählten Mitglieder.
    TAtlasIdeSafeDelete.Execute(mSession, AArgumentsJson, mPolicy, mMessage);
  end
  else if ACommand = TAtlasIdeReorderMember.cCommand then
  begin
    TAtlasIdeReorderMember.Execute(mSession, AArgumentsJson, TAtlasSettings.Current.MethodPlacement, mPolicy,
      mMessage);
  end;
end;

end.
