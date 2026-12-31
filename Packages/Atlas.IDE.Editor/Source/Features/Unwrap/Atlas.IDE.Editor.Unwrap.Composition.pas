/// <summary>Setzt die Befehle des Features „Umschließung entfernen“ zusammen und meldet das Hosting an und
/// ab.</summary>
/// <remarks>
/// Setzt die Befehle des Features „Umschließung entfernen“ (#657) aus dem Hosting zusammen (TAtlasUnwrapActions);
/// Install meldet das Hosting mit Sitzung, Meldungsansicht und Code-Änderungen aus der Shell an, Uninstall meldet es
/// ab. Die Befehle setzt die Shell.</remarks>
unit Atlas.IDE.Editor.Unwrap.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Unwrap.Contract,
  Atlas.IDE.Editor.Unwrap.Hosting.Command;

type
  TAtlasUnwrapComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasUnwrapActions; static;
    /// <summary>Umschließung entfernen (#657) anmelden: ASession liefert die laufende Sitzung, AMessage schreibt
    /// das Ergebnis in die Meldungsansicht, ACodeEdits wendet die Änderung an.</summary>
    class procedure Install(const ASession: TAtlasUnwrapSessionFunc; const AMessage: TProc<string>;
      const ACodeEdits: IAtlasCodeEdits); static;
    /// <summary>Hosting abmelden.</summary>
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
      TAtlasIdeUnwrap.Run;
    end;
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeUnwrap.Dismiss;
    end;
  Result.Modified :=
    procedure
    begin
      TAtlasIdeUnwrap.EditorModified;
    end;
end;

class procedure TAtlasUnwrapComposition.Install(const ASession: TAtlasUnwrapSessionFunc;
  const AMessage: TProc<string>; const ACodeEdits: IAtlasCodeEdits);
begin
  TAtlasIdeUnwrap.Install(ASession, AMessage, TAtlasUnwrapAnswers.New, ACodeEdits);
end;

class procedure TAtlasUnwrapComposition.Uninstall;
begin
  TAtlasIdeUnwrap.Uninstall;
end;

end.
