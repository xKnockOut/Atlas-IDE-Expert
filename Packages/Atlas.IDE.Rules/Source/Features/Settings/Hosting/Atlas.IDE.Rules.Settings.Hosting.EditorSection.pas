/// <summary>Abschnitt des Moduls Prüfregeln auf der Seite „Editor“ im Optionsdialog.</summary>
/// <remarks>Basislinie aktualisieren, DFM-Eigenschaftsregeln anwenden und die Marke „Wer gibt das frei?“ (#1877) samt
/// „nur Problemfälle“.</remarks>
unit Atlas.IDE.Rules.Settings.Hosting.EditorSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  /// <summary>Abschnitt des Moduls Prüfregeln auf der Seite „Editor“ im Optionsdialog.</summary>
  TAtlasRulesEditorSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.IDE.Rules.Settings.Hosting.Texts;

{ TAtlasRulesEditorSection }

procedure TAtlasRulesEditorSection.BuildRows;
begin
  Switch('baseline.update', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineUpdate));
  Switch('dfmRules.apply', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.DfmPropertyRules));
  Switch('editor.ownershipHints', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.OwnershipHints));
  Switch('editor.ownershipHints.onlyProblems',
    TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.OwnershipHintsOnlyProblems));
end;

function TAtlasRulesEditorSection.AreaId: string;
begin
  Result := 'Editor';
end;

end.
