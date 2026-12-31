/// <summary>Herkunft einer Ausgabe im Modul Suche: Dialog, Anfrage an den Server, Muster im Ergebnisfenster.</summary>
/// <remarks>
/// Herkunft einer Ausgabe im Modul Suche (#2613), Teil der Komposition: Der Befehl „Atlas-Suche: Herkunft einer
/// Ausgabe …“ öffnet den Eingabedialog (TAtlasOutputDialog), schickt den Text an atlas.server.findOutputSource
/// (startet den Server bei Bedarf) und zeigt je Zeile die passenden Muster im Ergebnisfenster von Base
/// (IAtlasResultsItems), Hinweise ohne Treffer in der Meldungszeile. Die Antwort erreicht das Modul nur, solange
/// sein Scope offen ist (Regel 3); beim Stopp gibt die Liste ihre Aktionen frei. Der letzte Text bleibt für den
/// nächsten Aufruf im Dialog stehen.</remarks>
unit Atlas.IDE.Search.Shell.OutputSource;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasSearchOutput = class
  public
    /// <summary>Dialog zeigen und die Ausgabe über AScope suchen.</summary>
    class procedure Run(const AScope: IAtlasModuleScope); static;
    /// <summary>Befehl sichtbar: search.output an.</summary>
    class function Visible: Boolean; static;
    /// <summary>Liste im Ergebnisfenster vom Modul lösen (Stopp).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Search.Shell.Results,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Search.OutputSource.Contract,
  Atlas.IDE.Search.OutputSource.Providers.Answer,
  Atlas.IDE.Search.OutputSource.Hosting.Dialog,
  Atlas.IDE.Search.Shell.Settings,
  Atlas.IDE.Search.Shell.Texts;

const
  /// <summary>Der erste Aufruf liest alle Projekt-Units, danach nur geänderte.</summary>
  cTimeoutMs = 60000;
  cCommand = 'atlas.server.findOutputSource';

var
  GLastText: string;

/// <summary>Anfrage und Antwort der Suche nach der Herkunft; ohne Zustand, deshalb je Aufruf neu.</summary>
function Answers: IAtlasOutputAnswers;
begin
  Result := TAtlasOutputAnswers.Create;
end;

procedure Hint(const AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

/// <summary>Antwort im Ergebnisfenster bzw. als Hinweis.</summary>
procedure Show(const AJson: string);
var
  mAnswer: TAtlasOutputAnswer;
  mResults: IAtlasResultsItems;
begin
  mAnswer := Answers.Parse(AJson);
  mResults := TAtlasSearchResults.Window;
  if not mAnswer.Answered then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputNoServer));
  end
  else if mAnswer.TracedLines = 0 then
  begin
    Hint(TAtlasSearchStrings.Fmt(TAtlasSearchTextId.OutputNoHits, [mAnswer.Units]));
  end
  else if mResults = nil then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputNoResults));
  end
  else
  begin
    mResults.ShowItems(Answers.ItemsOf(mAnswer,
      TAtlasSearchStrings.Fmt(TAtlasSearchTextId.OutputListTitle, [mAnswer.TracedLines, Length(mAnswer.Lines)])));
  end;
end;

function Texts: TAtlasOutputDialogTexts;
begin
  Result := Default(TAtlasOutputDialogTexts);
  Result.Title := TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputTitle);
  Result.Hint := TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputHint);
  Result.Search := TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputSearch);
  Result.Cancel := TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputCancel);
end;

{ TAtlasSearchOutput }

class procedure TAtlasSearchOutput.Run(const AScope: IAtlasModuleScope);
var
  mText: string;
begin
  mText := GLastText;
  if not TAtlasOutputDialog.Execute(Texts, mText) then
  begin
    Exit;
  end;
  GLastText := mText;
  if TAtlasIdeHost.ActiveSession = nil then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputNoServer));
    Exit;
  end;
  if not TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Search, cCommand,
    Answers.ArgumentsJson(mText), cTimeoutMs,
    procedure(AJson: string)
    begin
      Show(AJson);
    end) then
  begin
    Hint(TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputNoServer));
  end;
end;

class function TAtlasSearchOutput.Visible: Boolean;
begin
  Result := TAtlasSearchShellSettings.Current.SearchOutput;
end;

class procedure TAtlasSearchOutput.Release;
begin
  TAtlasSearchResults.Release(cAtlasOutputOwner);
end;

end.
