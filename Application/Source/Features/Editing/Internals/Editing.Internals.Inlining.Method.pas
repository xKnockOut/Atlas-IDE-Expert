/// <summary>„Methode einbetten“: ersetzt den Aufruf an der Einfügemarke durch den Rumpf der Methode.</summary>
/// <remarks>
/// „Methode einbetten“ (#103, Teil A): Der Aufruf an der Einfügemarke wird
/// durch den Rumpf ersetzt. Lokale Namen der Methode bekommen eindeutige
/// Namen; Parameter werden durch die Argumente ersetzt, wenn das die
/// Bedeutung nicht ändert, sonst durch Hilfsvariablen; Mitglieder bekommen
/// den Empfänger des Aufrufs. Ein Ergebnis aus einer einzigen Zuweisung
/// ersetzt den Aufruf direkt, sonst trägt es eine Variable &lt;Name&gt;Result.
/// Erlaubt sind ein Exit als letzte Anweisung und ein „if … then Exit“ auf
/// oberster Ebene; daraus wird ein if mit else.
///
/// Die Prüfungen und Umformungen laufen als Schritte über den Arbeitsstand
/// TMethodInliner; jede Prüfung liefert einen Grund oder ''.
///
/// Arbeitsstand in .State, Prüfungen in .Checks, Umformung in .Rewrite (#3096).</remarks>
unit Editing.Internals.Inlining.Method;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.Inlining.Types;

type
  TMethodInlining = class
  public
    /// <summary>„Methode einbetten“ für den Aufruf an APosition in ACaller; ACallee ist der Rumpf (dieselbe
    /// Datei oder eine andere). False mit Grund in AReason.</summary>
    class function Run(const ACaller: TInlineSource; const APosition: TTextPosition; const ACallee: TInlineCallee;
      const AOptions: TInlineOptions; out AAction: TCodeAction; out AReason: string): Boolean; static;
  end;

implementation

uses
  Editing.Internals.Inlining.Method.State,
  Editing.Internals.Inlining.Method.Rewrite,
  Atlas.Common.Localization.Texts;

type
  /// <summary>„Methode einbetten“: Prüfungen und Umformung als Schritte.</summary>
  TMethodInliner = class(TMethodInlinerRewrite)
  public
    function Execute(const APosition: TTextPosition): string;
    function Action: TCodeAction;
  end;

{ TMethodInliner: Rahmen }

function TMethodInliner.Execute(const APosition: TTextPosition): string;
begin
  Result := StartIssue(APosition);
  if Result = '' then
  begin
    Result := CalleeIssue;
  end;
  if Result = '' then
  begin
    Result := CallerIssue;
  end;
  if Result = '' then
  begin
    Result := ParametersIssue;
  end;
  if Result = '' then
  begin
    Result := FlowIssue;
  end;
  if Result = '' then
  begin
    Result := ExitIssue;
  end;
  if Result = '' then
  begin
    Result := RewriteIssue;
  end;
end;

function TMethodInliner.Action: TCodeAction;
begin
  Result := Default(TCodeAction);
  if IsMethod then
  begin
    Result.Title := cTexts[TInliningMethodText.InlineMethod].Fmt([ShortName]);
  end
  else
  begin
    Result.Title := cTexts[TInliningMethodText.InlineRoutine].Fmt([ShortName]);
  end;
  Result.Kind := cInlineKind;
  Result.Edits := Edits;
end;

{ TMethodInlining }

class function TMethodInlining.Run(const ACaller: TInlineSource; const APosition: TTextPosition;
  const ACallee: TInlineCallee; const AOptions: TInlineOptions; out AAction: TCodeAction;
  out AReason: string): Boolean;
var
  mInliner: TMethodInliner;
begin
  AAction := Default(TCodeAction);
  mInliner := TMethodInliner.Create(ACaller, ACallee, AOptions);
  try
    AReason := mInliner.Execute(APosition);
    Result := AReason = '';
    if Result then
    begin
      AAction := mInliner.Action;
    end;
  finally
    mInliner.Free;
  end;
end;

end.
