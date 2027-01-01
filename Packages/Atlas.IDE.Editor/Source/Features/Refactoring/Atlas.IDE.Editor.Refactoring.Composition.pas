/// <summary>Komposition der Refactorings: baut die Dienste aus Hosting und Base zusammen und hält den Befehl „Sicher
/// löschen“.</summary>
/// <remarks>Die Dienste von Base reicht die Komposition des Moduls herein (#3093). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Composition;

interface

uses
  System.SysUtils,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Commands,
  Atlas.IDE.Editor.Refactoring.Hosting.SafeDelete;

type
  TAtlasRefactoringComposition = record
  private class var
    FSafeDelete: TAtlasIdeSafeDeleteCommand;
  public
    /// <summary>Befehl „Sicher löschen“ anlegen: AView gibt Sitzung, Meldungszeile und obere Ansicht, ACommands die
    /// Umbauten nach dem heutigen Stand der Dienste.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView;
      const ACommands: TFunc<IAtlasRefactoringCommands>); static;
    /// <summary>Gibt den Befehl wieder frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle für Menü, Tasten und Palette; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasRefactoringActions; static;
    /// <summary>Dienste für die Befehle und die Methodenreihenfolge; ACodeEdits, AShowResults und APreview dürfen
    /// fehlen.</summary>
    class function Services(const ACodeEdits: IAtlasCodeEdits; const AShowResults: TAtlasRefactoringShowResults;
      const APreview: TAtlasRefactoringPreview): TAtlasRefactoringServices; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Hosting.Dialogs,
  Atlas.IDE.Editor.Refactoring.Hosting.Projects,
  Atlas.IDE.Editor.Refactoring.Hosting.Editor;

{ TAtlasRefactoringComposition }

class procedure TAtlasRefactoringComposition.Install(const AView: TAtlasEditorCommandView;
  const ACommands: TFunc<IAtlasRefactoringCommands>);
begin
  if FSafeDelete = nil then
  begin
    FSafeDelete := TAtlasIdeSafeDeleteCommand.Create(AView, ACommands);
  end;
end;

class procedure TAtlasRefactoringComposition.Uninstall;
begin
  FreeAndNil(FSafeDelete);
end;

class function TAtlasRefactoringComposition.Actions: TAtlasRefactoringActions;
begin
  Result := Default(TAtlasRefactoringActions);
  Result.SafeDelete :=
    procedure
    begin
      if FSafeDelete <> nil then
      begin
        FSafeDelete.Run;
      end;
    end;
end;

class function TAtlasRefactoringComposition.Services(const ACodeEdits: IAtlasCodeEdits;
  const AShowResults: TAtlasRefactoringShowResults; const APreview: TAtlasRefactoringPreview):
  TAtlasRefactoringServices;
begin
  Result := Default(TAtlasRefactoringServices);
  Result.CodeEdits := ACodeEdits;
  Result.Dialogs := TAtlasRefactoringDialogsHost.New;
  Result.Projects := TAtlasRefactoringProjectsHost.New;
  Result.Editor := TAtlasRefactoringEditorHost.New;
  Result.NewTimer := TAtlasRefactoringEditorHost.Timers();
  Result.ShowResults := AShowResults;
  Result.Preview := APreview;
  Result.ShowMessages :=
    procedure
    begin
      TAtlasRefactoringEditorHost.ShowMessages;
    end;
end;

end.
