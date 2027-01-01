/// <summary>Stellt Base den Regel-Editor für den Dialog der Einstellungsdateien.</summary>
/// <remarks>
/// Setzt IAtlasRuleEditorProvider aus Atlas.IDE.Base.Foundation.RuleEditor um (#1755). Den Regel-Editor selbst
/// (Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart) erzeugt die Shell des Moduls mit seinen Diensten; sie reicht dafür
/// eine Methodenreferenz herein.</remarks>
unit Atlas.IDE.Rules.Adapters.DialogProvider;

interface

uses
  Atlas.IDE.Base.Foundation.RuleEditor;

type
  /// <summary>Erzeugt den Regel-Editor für den Dialog AHost.</summary>
  TAtlasRuleEditorFactory = reference to function(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart;

  /// <summary>Anbieter des Regel-Editors für Base.</summary>
  TAtlasRulesDialogProvider = class(TInterfacedObject, IAtlasRuleEditorProvider)
  private
    FFactory: TAtlasRuleEditorFactory;
  public
    /// <summary>AFactory: erzeugt je Dialog einen Regel-Editor.</summary>
    constructor Create(const AFactory: TAtlasRuleEditorFactory);
    /// <inheritdoc/>
    function CreatePart(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart;
  end;

implementation

{ TAtlasRulesDialogProvider }

constructor TAtlasRulesDialogProvider.Create(const AFactory: TAtlasRuleEditorFactory);
begin
  inherited Create;
  FFactory := AFactory;
end;

function TAtlasRulesDialogProvider.CreatePart(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart;
begin
  Result := FFactory(AHost);
end;

end.
