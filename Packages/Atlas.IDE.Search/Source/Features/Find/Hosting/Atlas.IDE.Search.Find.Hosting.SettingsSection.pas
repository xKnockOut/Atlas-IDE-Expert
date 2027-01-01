/// <summary>Abschnitt „Suche im Editor“ des Moduls Suche auf der Seite „Units suchen“ im Optionsdialog.</summary>
/// <remarks>Suchleiste im Editor (#878, #893). Die Composition meldet ihn nach dem Abschnitt „Units suchen“ an; die
/// Reihenfolge der Anmeldung ist die der Zeilen.</remarks>
unit Atlas.IDE.Search.Find.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Abschnitt „Suche im Editor“ des Moduls Suche auf der Seite „Units suchen“ im Optionsdialog.</summary>
  TAtlasSearchBarSettingsSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Hosting.SettingsTexts;

const
  /// <summary>Kennung der Optionsseite „Units suchen“, kein angezeigter Text.</summary>
  cArea = 'Units suchen';

{ TAtlasSearchBarSettingsSection }

procedure TAtlasSearchBarSettingsSection.BuildRows;
begin
  // Suchleiste im Editor (#878); Ersetzen, Regex, Verlauf und Bereiche über Dateien (#893).
  Title(TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Title));
  Switch('search.replaceIdeSearch', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Replace));
  Switch('search.resultsInMessages', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Messages));
  Switch('search.replace', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.ReplaceBar));
  Switch('search.regex', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Regex));
  Switch('search.preserveCase', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.PreserveCase));
  // Werte in allen Schreibweisen (#2607).
  Switch('search.value', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Value));
  Switch('search.valueSystemColors', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.ValueSystemColors));
  Switch('search.history.vcs', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.HistoryVcs));
  Switch('search.meaning', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Meaning));
  Switch('search.output', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.Output));
  Switch('search.selectAll', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.SelectAll));
  Number('search.history', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.History));
  Switch('search.multiFile', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.MultiFile));
  Switch('search.fileMasks', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.FileMasks));
  Line('search.fileMasks.default', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.FileMasksDefault));
  Switch('search.fromFirstHit', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.FromFirst));
  Switch('search.resultsByRoutine', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.ByRoutine));
  Switch('search.formHitsInDesigner', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.FormHits));
  // Trefferlisten festhalten (#2292).
  Number('search.keptResults', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.KeptResults));
  Key('keys.searchKeepResults', TAtlasSearchBarPageStrings.Text(TAtlasSearchBarPageTextId.KeepKey));
end;

function TAtlasSearchBarSettingsSection.AreaId: string;
begin
  Result := cArea;
end;

end.
