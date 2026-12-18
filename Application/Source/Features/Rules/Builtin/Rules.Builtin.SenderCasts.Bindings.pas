/// <summary>Bindungen von Ereignis-Handlern an Komponenten für die Regel sender-cast-mismatch.</summary>
/// <remarks>
/// Bindungen von Ereignis-Handlern an Komponenten für die Regel sender-cast-mismatch (#3401): Welche Komponente (mit
/// welcher Klasse) hängt an welchem Handler? Quellen: die Formulardatei der Unit, die Formulardateien der Vorfahren
/// bei einem geerbten Formular (der nächste Vorfahr gewinnt je Komponente und Ereignis) und Zuweisungen
/// Komponente.OnXyz := Handler im Code der Unit. Die Klasse einer Komponente im Code kommt aus der Formulardatei (genau
/// diese Klasse) oder aus dem Feld der Klasse (nur der deklarierte Typ, die Komponente kann eine Ableitung sein).
/// Komponenten anderer Units kennt die Regel nicht.
/// </remarks>
unit Rules.Builtin.SenderCasts.Bindings;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Rules.Contract,
  Atlas.Common.Dfm.EventHandlers,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry;

type
  TSenderBinding = record
    /// <summary>Klasse, in der der Handler als Methode steht (Formularklasse bzw. Klasse der zuweisenden Methode).
    /// </summary>
    HandlerClass: string;
    Handler: string;
    Component: string;
    /// <summary>Klasse der Komponente wie in der Formulardatei bzw. am Feld; '' = unbekannt.</summary>
    ComponentClass: string;
    Event: string;
    /// <summary>Die Komponente hat genau diese Klasse (Formulardatei); sonst ist es der deklarierte Typ.</summary>
    Exact: Boolean;
    /// <summary>Aus einer Formulardatei (nicht aus dem Code).</summary>
    FromForm: Boolean;
  end;

  TSenderBindings = class
  private
    FContext: TRuleContext;
    FAncestry: TAncestry;
    FUnit: TUnitIndex;
    FFormClass: string;
    FComponents: TDictionary<string, string>;
    FFound: TArray<TSenderBinding>;
    /// <summary>Hat eine Formulardatei das Ereignis AEvent der Komponente AComponent schon belegt?</summary>
    function HasFormBinding(const AComponent, AEvent: string): Boolean;
    /// <summary>Bindung aus einer Formulardatei; ein Ereignis, das ein näheres Formular belegt, ersetzt das des
    /// Vorfahren.</summary>
    procedure AddFormBinding(const AFormClass: string; const AHandler: TEventHandler);
    /// <summary>Bindungen aus der Formulardatei AFileName mit dem Text AText; die Klasse AFormClass hat die
    /// Handler.</summary>
    procedure AddFormFile(const AText, AFileName, AFormClass: string);
    /// <summary>Bindungen aus der Formulardatei der geprüften Unit.</summary>
    procedure AddForms;
    /// <summary>Bindungen aus den Formulardateien der Vorfahren der Formularklasse.</summary>
    procedure AddAncestorForms;
    /// <summary>Deklarierter Typ des Felds AName der Klasse AContainer in der Unit; '' ohne.</summary>
    function FieldTypeOf(const AName, AContainer: string): string;
    /// <summary>Klasse der Komponente AName in einer Methode der Klasse AContainer; AExact: aus der Formulardatei statt
    /// aus dem Feldtyp.</summary>
    function ClassOf(const AName, AContainer: string; out AExact: Boolean): string;
    /// <summary>Bindungen aus Zuweisungen von Handlern im Code.</summary>
    procedure AddCodeBindings;
  public
    /// <summary>Bindungen für die Unit aus AContext mit den Vorfahren AAncestry und dem Index AUnit.</summary>
    constructor Create(const AContext: TRuleContext; AAncestry: TAncestry; const AUnit: TUnitIndex);
    destructor Destroy; override;
    /// <summary>Bindungen der Unit des Kontexts; AAncestry kennt die Klassen der Unit, AUnit ist ihr Index.</summary>
    class function Collect(const AContext: TRuleContext; AAncestry: TAncestry;
      const AUnit: TUnitIndex): TArray<TSenderBinding>; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Pascal.UsesClauses,
  Rules.Builtin.Forms.Ancestors,
  Rules.Trees;

constructor TSenderBindings.Create(const AContext: TRuleContext; AAncestry: TAncestry; const AUnit: TUnitIndex);
begin
  inherited Create;
  FContext := AContext;
  FAncestry := AAncestry;
  FUnit := AUnit;
  FComponents := TDictionary<string, string>.Create;
end;

destructor TSenderBindings.Destroy;
begin
  FComponents.Free;
  inherited Destroy;
end;

class function TSenderBindings.Collect(const AContext: TRuleContext; AAncestry: TAncestry;
  const AUnit: TUnitIndex): TArray<TSenderBinding>;
var
  mBindings: TSenderBindings;
begin
  mBindings := TSenderBindings.Create(AContext, AAncestry, AUnit);
  try
    mBindings.AddForms;
    mBindings.AddCodeBindings;
    Result := mBindings.FFound;
  finally
    mBindings.Free;
  end;
end;

function TSenderBindings.HasFormBinding(const AComponent, AEvent: string): Boolean;
var
  mBinding: TSenderBinding;
begin
  for mBinding in FFound do
  begin
    if mBinding.FromForm and SameText(mBinding.Component, AComponent) and SameText(mBinding.Event, AEvent) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

// Bindung aus einer Formulardatei; die Klasse AFormClass hat die Methode. Ein Ereignis, das ein näheres Formular schon
// belegt, ersetzt das des Vorfahren.
procedure TSenderBindings.AddFormBinding(const AFormClass: string; const AHandler: TEventHandler);
var
  mBinding: TSenderBinding;
begin
  if (AHandler.Handler = '') or HasFormBinding(AHandler.Component, AHandler.Event) then
  begin
    Exit;
  end;
  mBinding := Default(TSenderBinding);
  mBinding.HandlerClass := AFormClass;
  mBinding.Handler := AHandler.Handler;
  mBinding.Component := AHandler.Component;
  mBinding.ComponentClass := AHandler.ComponentClass;
  mBinding.Event := AHandler.Event;
  mBinding.Exact := True;
  mBinding.FromForm := True;
  FFound := FFound + [mBinding];
end;

procedure TSenderBindings.AddFormFile(const AText, AFileName, AFormClass: string);
var
  mForm: TEventHandlerForm;
  mHandler: TEventHandler;
  mModel: TFormModel;
  mComponent: TFormComponent;
begin
  mForm.FileName := AFileName;
  mForm.Text := AText;
  for mHandler in TEventHandlers.FromForm(mForm, '', nil) do
  begin
    AddFormBinding(AFormClass, mHandler);
  end;
  mModel := TFormModel.Create(AText);
  try
    for mComponent in mModel.Components do
    begin
      if not FComponents.ContainsKey(LowerCase(mComponent.Obj.Name)) then
      begin
        FComponents.Add(LowerCase(mComponent.Obj.Name), mComponent.Obj.TypeName);
      end;
    end;
  finally
    mModel.Free;
  end;
end;

procedure TSenderBindings.AddAncestorForms;
var
  mParent: string;
  mForm: TAncestorForm;
begin
  mParent := FAncestry.ParentOf(FFormClass);
  if (mParent = '') or SameText(mParent, 'TObject') then
  begin
    Exit;
  end;
  for mForm in TFormAncestors.Collect(FContext, mParent, TPascalUses.UsedUnits(FContext.Tree.Tokens)) do
  begin
    AddFormFile(mForm.Text, mForm.FileName, FFormClass);
  end;
end;

procedure TSenderBindings.AddForms;
var
  mModel: TFormModel;
begin
  if FContext.FormText = '' then
  begin
    Exit;
  end;
  mModel := TFormModel.Create(FContext.FormText);
  try
    FFormClass := mModel.FormClass;
  finally
    mModel.Free;
  end;
  AddFormFile(FContext.FormText, FContext.FormFile, FFormClass);
  if (FFormClass <> '') and ContainsText(FContext.FormText, 'inherited') then
  begin
    AddAncestorForms;
  end;
end;

// Deklarierter Typ des Feldes AName der Klasse AContainer in der Unit; '' ohne.
function TSenderBindings.FieldTypeOf(const AName, AContainer: string): string;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in FUnit.Symbols do
  begin
    if (mSymbol.Kind = TIndexSymbolKind.Field) and SameText(mSymbol.Name, AName) and
      SameText(mSymbol.Container, AContainer) then
    begin
      Exit(mSymbol.TypeName);
    end;
  end;
  Result := '';
end;

// Klasse der Komponente AName (Self. davor zählt nicht) in einer Methode der Klasse AContainer.
function TSenderBindings.ClassOf(const AName, AContainer: string; out AExact: Boolean): string;
var
  mName: string;
begin
  AExact := False;
  Result := '';
  mName := AName;
  if StartsText('Self.', mName) then
  begin
    Delete(mName, 1, Length('Self.'));
  end;
  if (mName = '') or (Pos('.', mName) > 0) then
  begin
    Exit;
  end;
  AExact := FComponents.TryGetValue(LowerCase(mName), Result);
  if not AExact then
  begin
    Result := FieldTypeOf(mName, AContainer);
  end;
end;

procedure TSenderBindings.AddCodeBindings;
var
  mHandler: TEventHandler;
  mBinding: TSenderBinding;
begin
  if not TEventHandlers.MayAssignHandlers(FContext.Text) then
  begin
    Exit;
  end;
  for mHandler in TEventHandlers.FromCode(FContext.Tree, '', FContext.Text, nil, False) do
  begin
    mBinding := Default(TSenderBinding);
    mBinding.HandlerClass := mHandler.Container;
    mBinding.Handler := mHandler.Handler;
    mBinding.Component := mHandler.Component;
    mBinding.Event := mHandler.Event;
    mBinding.ComponentClass := ClassOf(mHandler.Component, mHandler.Container, mBinding.Exact);
    FFound := FFound + [mBinding];
  end;
end;

end.
