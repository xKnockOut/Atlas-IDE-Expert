/// <summary>Setzt die Befehle des Features „Umschließung entfernen“ zusammen und meldet das Hosting an und
/// ab.</summary>
/// <remarks>Install nimmt Sitzung, Meldungsansicht und Code-Änderungen aus der Shell; die Shell setzt auch die Befehle
/// (#657).</remarks>
unit Atlas.IDE.Editor.Unwrap.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Unwrap.Contract,
  Atlas.IDE.Editor.Unwrap.Hosting.Command;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasUnwrapComposition = record
  private class var
    FCommand: TAtlasIdeUnwrap;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasUnwrapActions; static;
    /// <summary>Umschließung entfernen (#657) anmelden: ASession liefert die laufende Sitzung, AMessage schreibt
    /// das Ergebnis in die Meldungsansicht, ACodeEdits wendet die Änderung an.</summary>
    class procedure Install(const ASession: TAtlasUnwrapSessionFunc; const AMessage: TProc<string>;
      const ACodeEdits: IAtlasCodeEdits); static;
    /// <summary>Hosting abmelden und freigeben.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Unwrap.Providers.Answer;

{ TAtlasUnwrapComposition }

class function TAtlasUnwrapComposition.Actions: TAtlasUnwrapActions;
begin
  Result := Default(TAtlasUnwrapActions);
  Result.Command :=
    procedure
    begin
      // RunCommand und CloseCommand nehmen auch nil (ohne Install).
      TAtlasIdeUnwrap.RunCommand(FCommand);
    end;
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeUnwrap.CloseCommand(FCommand);
    end;
  Result.Modified :=
    procedure
    begin
      if FCommand <> nil then
      begin
        FCommand.EditorModified;
      end;
    end;
end;

class procedure TAtlasUnwrapComposition.Install(const ASession: TAtlasUnwrapSessionFunc;
  const AMessage: TProc<string>; const ACodeEdits: IAtlasCodeEdits);
begin
  if FCommand = nil then
  begin
    FCommand := TAtlasIdeUnwrap.Create(ASession, AMessage, TAtlasUnwrapAnswers.New, ACodeEdits);
  end;
end;

class procedure TAtlasUnwrapComposition.Uninstall;
begin
  FreeAndNil(FCommand);
end;

end.
