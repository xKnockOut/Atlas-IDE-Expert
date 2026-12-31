/// <summary>Herkunft einer Ausgabe: Dialog, Anfrage an den Server, Muster im Ergebnisfenster oder Hinweis.</summary>
/// <remarks>
/// Ablauf von „Herkunft einer Ausgabe“ (#2613): Eingabedialog (TAtlasOutputDialog), der Text geht an
/// atlas.server.findOutputSource, je Zeile stehen die passenden Muster im Ergebnisfenster von Base
/// (IAtlasResultsItems), Hinweise ohne Treffer in der Meldungszeile. Server, Ergebnisfenster, Hinweis und Dialog
/// reicht die Shell als TAtlasOutputServices herein; die Antwort erreicht das Modul nur, solange es angemeldet ist
/// (Regel 3). Der letzte Text bleibt für den nächsten Aufruf im Dialog stehen.</remarks>
unit Atlas.IDE.Search.OutputSource.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Search.OutputSource.Contract;

type
  /// <summary>Befehl an den Server im Hintergrund; startet ihn bei Bedarf. ADone läuft im Hauptthread und nur, solange
  /// das Modul angemeldet ist. False = nicht gestartet.</summary>
  TAtlasOutputCommand = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Text eingeben lassen, vorbelegt mit AText; False bei Abbrechen.</summary>
  TAtlasOutputInput = reference to function(var AText: string): Boolean;

  /// <summary>Was die Suche nach der Herkunft von Base und dem Dialog braucht; die Shell des Moduls setzt es.</summary>
  TAtlasOutputServices = record
    Answers: IAtlasOutputAnswers;
    Command: TAtlasOutputCommand;
    /// <summary>Hinweis an den Benutzer.</summary>
    Hint: TProc<string>;
    /// <summary>Ergebnisfenster; nil, solange Base keins bereitstellt.</summary>
    Results: TFunc<IAtlasResultsItems>;
    Input: TAtlasOutputInput;
  end;

  TAtlasOutputSearch = class
  public const
    cCommand = 'atlas.server.findOutputSource';
    /// <summary>Der erste Aufruf liest alle Projekt-Units, danach nur geänderte.</summary>
    cTimeoutMs = 60000;
  private class var
    FLastText: string;
  public
    /// <summary>Dialog zeigen und die Ausgabe suchen; die Muster zeigt das Ergebnisfenster bzw. ein Hinweis.</summary>
    class procedure Run(const AServices: TAtlasOutputServices); static;
    /// <summary>Eingabedialog mit seinen Texten (Dienst Input).</summary>
    class function InputDialog(var AText: string): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Search.OutputSource.Hosting.Dialog,
  Atlas.IDE.Search.OutputSource.Hosting.Texts;

/// <summary>Antwort im Ergebnisfenster bzw. als Hinweis.</summary>
procedure Show(const AServices: TAtlasOutputServices; const AJson: string);
var
  mAnswer: TAtlasOutputAnswer;
  mResults: IAtlasResultsItems;
begin
  mAnswer := AServices.Answers.Parse(AJson);
  mResults := AServices.Results();
  if not mAnswer.Answered then
  begin
    AServices.Hint(TAtlasOutputStrings.Text(TAtlasOutputTextId.NoServer));
  end
  else if mAnswer.TracedLines = 0 then
  begin
    AServices.Hint(TAtlasOutputStrings.Fmt(TAtlasOutputTextId.NoHits, [mAnswer.Units]));
  end
  else if mResults = nil then
  begin
    AServices.Hint(TAtlasOutputStrings.Text(TAtlasOutputTextId.NoResults));
  end
  else
  begin
    mResults.ShowItems(AServices.Answers.ItemsOf(mAnswer,
      TAtlasOutputStrings.Fmt(TAtlasOutputTextId.ListTitle, [mAnswer.TracedLines, Length(mAnswer.Lines)])));
  end;
end;

/// <summary>Rückruf für die Antwort; eigene Routine, damit der Rahmen nur die Dienste hält.</summary>
function Answer(const AServices: TAtlasOutputServices): TProc<string>;
begin
  Result :=
    procedure(AJson: string)
    begin
      Show(AServices, AJson);
    end;
end;

{ TAtlasOutputSearch }

class function TAtlasOutputSearch.InputDialog(var AText: string): Boolean;
var
  mTexts: TAtlasOutputDialogTexts;
begin
  mTexts := Default(TAtlasOutputDialogTexts);
  mTexts.Title := TAtlasOutputStrings.Text(TAtlasOutputTextId.Title);
  mTexts.Hint := TAtlasOutputStrings.Text(TAtlasOutputTextId.Hint);
  mTexts.Search := TAtlasOutputStrings.Text(TAtlasOutputTextId.Search);
  mTexts.Cancel := TAtlasOutputStrings.Text(TAtlasOutputTextId.Cancel);
  Result := TAtlasOutputDialog.Execute(mTexts, AText);
end;

class procedure TAtlasOutputSearch.Run(const AServices: TAtlasOutputServices);
var
  mText: string;
begin
  mText := FLastText;
  if not AServices.Input(mText) then
  begin
    Exit;
  end;
  FLastText := mText;
  if not AServices.Command(cCommand, AServices.Answers.ArgumentsJson(mText), cTimeoutMs, Answer(AServices)) then
  begin
    AServices.Hint(TAtlasOutputStrings.Text(TAtlasOutputTextId.NoServer));
  end;
end;

end.
