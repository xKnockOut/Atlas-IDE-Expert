/// <summary>Entscheidungen des Parameter-Hints als IAtlasSignatureRules für Editor und Hint.</summary>
/// <remarks>
/// Reicht an die Logik ohne Fenster weiter (TAtlasCallScanner, TAtlasSignatureEditorPlan, TAtlasSignatureFormats,
/// TAtlasSignatureController, TAtlasSignatureValueLine, TAtlasSignatureHintText).
/// Die Komposition des Moduls legt sie an und gibt sie dem Editor; das Fenster kennt nur den Vertrag.</remarks>
unit Atlas.IDE.Editor.Signature.Providers.Rules;

interface

uses
  System.Types,
  System.Classes,
  Atlas.IDE.Editor.Signature.Contract;

type
  TAtlasSignatureRules = class(TInterfacedObject, IAtlasSignatureRules)
  public
    /// <inheritdoc/>
    function Scan(const AText: string; ACaret: Integer): TAtlasCallSite;
    /// <inheritdoc/>
    function Key(AKey: Word; AShift: TShiftState; AActive: Boolean; ACount: Integer): TAtlasSignatureKey;
    /// <inheritdoc/>
    function Step(const ASite: TAtlasCallSite; AOpenParen: Integer): TAtlasSignatureStep;
    /// <inheritdoc/>
    function StillAtCall(const ASite: TAtlasCallSite; AOpenParen: Integer): Boolean;
    /// <inheritdoc/>
    function TakesOverload(const APreferredName, AName: string; AIndex, ACount: Integer): Boolean;
    /// <inheritdoc/>
    function Reopens(const ASite: TAtlasCallSite; const ADismissed: TAtlasSignatureDismissed;
      const AFileName: string): Boolean;
    /// <inheritdoc/>
    function RemovedParen(const ALast: TAtlasSignatureLastLine; const AFileName: string; ALine: Integer;
      const ALineText: string; AActive: Boolean): Boolean;
    /// <inheritdoc/>
    function FormatDue(var AState: TAtlasSignatureFormatState; const AText: string; ACaret: Integer): Boolean;
    /// <inheritdoc/>
    function ParenRun(const AText: string; ACaret, AOpenParen, ACharacter: Integer): string;
    /// <inheritdoc/>
    function ScrollShift(AOpenedTop, ANowTop, ARowHeight: Integer): Integer;
    /// <inheritdoc/>
    function FormatLine(const AFormat: TAtlasSignatureFormat; AArgument: Integer): TAtlasFormatLine;
    /// <inheritdoc/>
    function FormatMarks(const AFormat: TAtlasSignatureFormat): TArray<TAtlasFormatMark>;
    /// <inheritdoc/>
    function CountFits(const ASignature: TAtlasSignature; AParameter: Integer): Boolean;
    /// <inheritdoc/>
    function TooManyArguments(const AHelp: TAtlasSignatureHelp; AParameter: Integer): Boolean;
    /// <inheritdoc/>
    function ValueChips(const AValues: TAtlasSignatureValues; AParameter, AAvailable, ASeparatorWidth: Integer;
      const AWidth: TAtlasSignatureTextWidth): TArray<TAtlasSignatureValueChip>;
    /// <inheritdoc/>
    function ParameterDoc(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer):
      TAtlasSignatureParameterDoc;
    /// <inheritdoc/>
    function Summary(const AHelp: TAtlasSignatureHelp; ASignature: Integer): string;
    /// <inheritdoc/>
    function CrumbParts(const AOuter: TArray<string>; const ACallName: string): TArray<string>;
    /// <inheritdoc/>
    function LabelLines(const ALabel: string; AAvailable, AIndent: Integer;
      const AWidth: TAtlasSignatureSpanWidth): TArray<TPoint>;
    /// <inheritdoc/>
    function PopupBounds(const AAnchor, AArea: TRect; AAbove: Boolean; AWidth, AHeight: Integer): TRect;
    /// <inheritdoc/>
    function Spoken(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer; const APlaceholder,
      AValues: string): string;
    /// <inheritdoc/>
    function NewController(const AView: IAtlasSignatureView): IAtlasSignatureController;
  end;

implementation

uses
  Atlas.IDE.Editor.Signature.Internals.CallScanner,
  Atlas.IDE.Editor.Signature.Internals.Controller,
  Atlas.IDE.Editor.Signature.Internals.EditorPlan,
  Atlas.IDE.Editor.Signature.Internals.Format,
  Atlas.IDE.Editor.Signature.Internals.HintText,
  Atlas.IDE.Editor.Signature.Internals.ValueLine;

{ TAtlasSignatureRules }

function TAtlasSignatureRules.Scan(const AText: string; ACaret: Integer): TAtlasCallSite;
begin
  Result := TAtlasCallScanner.Scan(AText, ACaret);
end;

function TAtlasSignatureRules.Key(AKey: Word; AShift: TShiftState; AActive: Boolean; ACount: Integer):
  TAtlasSignatureKey;
begin
  Result := TAtlasSignatureEditorPlan.Key(AKey, AShift, AActive, ACount);
end;

function TAtlasSignatureRules.Step(const ASite: TAtlasCallSite; AOpenParen: Integer): TAtlasSignatureStep;
begin
  Result := TAtlasSignatureEditorPlan.Step(ASite, AOpenParen);
end;

function TAtlasSignatureRules.StillAtCall(const ASite: TAtlasCallSite; AOpenParen: Integer): Boolean;
begin
  Result := TAtlasSignatureEditorPlan.StillAtCall(ASite, AOpenParen);
end;

function TAtlasSignatureRules.TakesOverload(const APreferredName, AName: string; AIndex, ACount: Integer): Boolean;
begin
  Result := TAtlasSignatureEditorPlan.TakesOverload(APreferredName, AName, AIndex, ACount);
end;

function TAtlasSignatureRules.Reopens(const ASite: TAtlasCallSite; const ADismissed: TAtlasSignatureDismissed;
  const AFileName: string): Boolean;
begin
  Result := TAtlasSignatureEditorPlan.Reopens(ASite, ADismissed, AFileName);
end;

function TAtlasSignatureRules.RemovedParen(const ALast: TAtlasSignatureLastLine; const AFileName: string;
  ALine: Integer; const ALineText: string; AActive: Boolean): Boolean;
begin
  Result := TAtlasSignatureEditorPlan.RemovedParen(ALast, AFileName, ALine, ALineText, AActive);
end;

function TAtlasSignatureRules.FormatDue(var AState: TAtlasSignatureFormatState; const AText: string;
  ACaret: Integer): Boolean;
begin
  Result := TAtlasSignatureEditorPlan.FormatDue(AState, AText, ACaret);
end;

function TAtlasSignatureRules.ParenRun(const AText: string; ACaret, AOpenParen, ACharacter: Integer): string;
begin
  Result := TAtlasSignatureEditorPlan.ParenRun(AText, ACaret, AOpenParen, ACharacter);
end;

function TAtlasSignatureRules.ScrollShift(AOpenedTop, ANowTop, ARowHeight: Integer): Integer;
begin
  Result := TAtlasSignatureEditorPlan.ScrollShift(AOpenedTop, ANowTop, ARowHeight);
end;

function TAtlasSignatureRules.FormatLine(const AFormat: TAtlasSignatureFormat; AArgument: Integer):
  TAtlasFormatLine;
begin
  Result := TAtlasSignatureFormats.Line(AFormat, AArgument);
end;

function TAtlasSignatureRules.FormatMarks(const AFormat: TAtlasSignatureFormat): TArray<TAtlasFormatMark>;
begin
  Result := TAtlasSignatureFormats.Marks(AFormat);
end;

function TAtlasSignatureRules.CountFits(const ASignature: TAtlasSignature; AParameter: Integer): Boolean;
begin
  Result := TAtlasSignatureController.CountFits(ASignature, AParameter);
end;

function TAtlasSignatureRules.TooManyArguments(const AHelp: TAtlasSignatureHelp; AParameter: Integer): Boolean;
begin
  Result := TAtlasSignatureController.TooManyArguments(AHelp, AParameter);
end;

function TAtlasSignatureRules.ValueChips(const AValues: TAtlasSignatureValues; AParameter, AAvailable,
  ASeparatorWidth: Integer; const AWidth: TAtlasSignatureTextWidth): TArray<TAtlasSignatureValueChip>;
begin
  Result := TAtlasSignatureValueLine.Chips(AValues, AParameter, AAvailable, ASeparatorWidth, AWidth);
end;

function TAtlasSignatureRules.ParameterDoc(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer):
  TAtlasSignatureParameterDoc;
begin
  Result := TAtlasSignatureHintText.ParameterDoc(AHelp, ASignature, AParameter);
end;

function TAtlasSignatureRules.Summary(const AHelp: TAtlasSignatureHelp; ASignature: Integer): string;
begin
  Result := TAtlasSignatureHintText.Summary(AHelp, ASignature);
end;

function TAtlasSignatureRules.CrumbParts(const AOuter: TArray<string>; const ACallName: string): TArray<string>;
begin
  Result := TAtlasSignatureHintText.CrumbParts(AOuter, ACallName);
end;

function TAtlasSignatureRules.LabelLines(const ALabel: string; AAvailable, AIndent: Integer;
  const AWidth: TAtlasSignatureSpanWidth): TArray<TPoint>;
begin
  Result := TAtlasSignatureHintText.LabelLines(ALabel, AAvailable, AIndent, AWidth);
end;

function TAtlasSignatureRules.PopupBounds(const AAnchor, AArea: TRect; AAbove: Boolean; AWidth,
  AHeight: Integer): TRect;
begin
  Result := TAtlasSignatureHintText.PopupBounds(AAnchor, AArea, AAbove, AWidth, AHeight);
end;

function TAtlasSignatureRules.Spoken(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer;
  const APlaceholder, AValues: string): string;
begin
  Result := TAtlasSignatureHintText.Spoken(AHelp, ASignature, AParameter, APlaceholder, AValues);
end;

function TAtlasSignatureRules.NewController(const AView: IAtlasSignatureView): IAtlasSignatureController;
begin
  Result := TAtlasSignatureController.Create(AView);
end;

end.
