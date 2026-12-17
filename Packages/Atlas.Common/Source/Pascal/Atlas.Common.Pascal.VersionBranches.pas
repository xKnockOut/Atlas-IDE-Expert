/// <summary>Findet veraltete Versionszweige, deren Bedingung für alle unterstützten Delphi-Versionen gleich
/// ausfällt.</summary>
/// <remarks>
/// Veraltete Versionszweige (#574): bedingte Zweige, deren Bedingung für alle unterstützten Delphi-Versionen denselben
/// Wert hat ({$IF CompilerVersion &lt; 20} immer falsch, {$IFDEF UNICODE} immer wahr, {$IFDEF VER150} immer falsch).
///
/// Ein Zweig ({$IF}, {$IFDEF}, {$IFNDEF} bis {$IFEND} oder {$ENDIF}, mit {$ELSEIF} und {$ELSE}) ist veraltet, wenn für
/// jede Compilerversion der unterstützten Versionen und jede Belegung der unbekannten Symbole darin derselbe Teil
/// gewählt wird. Symbole, die vom Compiler abhängen (VER…, UNICODE, CONDITIONALEXPRESSIONS), kennt der Auswerter je
/// Version; jedes andere Symbol (eigene, MSWINDOWS, DEBUG …) ist unbekannt und wird mit beiden Werten durchgespielt:
/// {$IF (CompilerVersion &lt; 20) or Defined(MYLIB)} bleibt deshalb stehen, {$IF (CompilerVersion &lt; 20) and
/// Defined(MYLIB)} ist immer falsch. Alles, was der Auswerter nicht kennt (Konstanten des Codes, Declared, {$IFOPT}),
/// macht den Zweig unbestimmt; er bleibt unangetastet. Mehr als cMaxUnknown unbekannte Symbole in einem Zweig auch.
///
/// Auflösen: Die Direktiven und der nie gewählte Teil verschwinden, der gewählte Teil bleibt ohne Direktive stehen.
/// Steht eine Direktive allein in ihrer Zeile, geht die ganze Zeile mit. Verschachtelte Zweige im gewählten Teil
/// löst Replacement gleich mit auf, soweit auch sie veraltet sind.</remarks>
unit Atlas.Common.Pascal.VersionBranches;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Ein veralteter Zweig samt dem Text, der an seine Stelle tritt.</summary>
  TObsoleteBranch = record
    /// <summary>Die öffnende Direktive ({$IF …}), Stelle des Befunds.</summary>
    Opening: TTextRange;
    /// <summary>Der ganze Zweig von der öffnenden bis hinter die schließende Direktive (bei einer Direktive allein in
    /// ihrer Zeile samt Zeilenumbruch).</summary>
    Block: TTextRange;
    /// <summary>Bedingung der öffnenden Direktive, z. B. "CompilerVersion &lt; 20" oder "UNICODE".</summary>
    Condition: string;
    /// <summary>Text der öffnenden Direktive, z. B. "{$IFNDEF UNICODE}".</summary>
    Directive: string;
    /// <summary>Text anstelle des Blocks, mit aufgelösten verschachtelten Zweigen.</summary>
    Replacement: string;
    /// <summary>Gewählter Teil: 0 = erster Teil, 1 = {$ELSEIF}/{$ELSE} …; -1 = keiner, der Block fällt weg.</summary>
    Kept: Integer;
    /// <summary>Der Zweig liegt in einem anderen veralteten Zweig, den dessen Auflösung miterledigt.</summary>
    Nested: Boolean;
  end;

  TVersionBranches = class
  public const
    /// <summary>Mehr unbekannte Symbole in einem Zweig werden nicht durchgespielt (2^n Belegungen).</summary>
    cMaxUnknown = 4;
  public
    /// <summary>Alle veralteten Zweige in AText für die Compilerversionen AVersions (siehe
    /// TSupportedVersions.Samples), nach Beginn des Blocks geordnet; verschachtelte stehen auch darin.</summary>
    class function Find(const AText: string; const AVersions: TArray<Double>): TArray<TObsoleteBranch>; static;
    /// <summary>Text mit allen äußersten veralteten Zweigen aufgelöst.</summary>
    class function Resolve(const AText: string; const AVersions: TArray<Double>): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.StrUtils,
  Atlas.Text.Lines.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.ConditionalScanner,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.Preprocessor.Expressions,
  Atlas.Common.DelphiVersions.Supported;

type
  {$SCOPEDENUMS ON}
  TPartKind = (Opening, Alternative, Fallback, Closing);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Teil eines Zweigs: die Direktive und der Text bis zur nächsten.</summary>
  TPart = record
    Kind: TPartKind;
    /// <summary>Name der Direktive in Großbuchstaben (IF, IFDEF, IFNDEF, IFOPT, ELSEIF, ELSE, IFEND, ENDIF).</summary>
    DirectiveName: string;
    /// <summary>Bedingung als Ausdruck für den Auswerter; '' bei ELSE und IFOPT.</summary>
    Expression: string;
    /// <summary>Text der Bedingung, wie sie in der Direktive steht.</summary>
    Condition: string;
    /// <summary>Symbole der Bedingung in Großbuchstaben.</summary>
    Names: TArray<string>;
    /// <summary>Beginn der Direktive und Ende hinter ihr (ab 0), erweitert um die Zeile, wenn sie allein steht.</summary>
    From, Till: Integer;
    /// <summary>Beginn und Ende der Direktive selbst (ab 0).</summary>
    Start, Stop: Integer;
  end;

  TBlock = class
  public
    Parts: TList<TPart>;
    /// <summary>Hinter der schließenden Direktive (mit Zeile); -1 solange offen.</summary>
    CloseTill: Integer;
    Children: TObjectList<TBlock>;
    Obsolete: Boolean;
    Kept: Integer;
    constructor Create;
    destructor Destroy; override;
    function Start: Integer;
  end;

  /// <summary>Zerlegt den Text in Blöcke und bestimmt die veralteten.</summary>
  TBranchRun = class
  private
    FText: string;
    FVersions: TArray<Double>;
    FRoots: TObjectList<TBlock>;
    FLineStarts: TArray<Integer>;
    function PositionOf(AOffset: Integer): TTextPosition;
    function RangeOf(AFrom, ATill: Integer): TTextRange;
    function LineStart(AOffset: Integer): Integer;
    function LineEnd(AOffset: Integer): Integer;
    function MakePart(const AToken: TPascalToken; const ADirective: string; AKind: TPartKind): TPart;
    procedure Build;
    procedure Decide(ABlock: TBlock);
    function Selected(ABlock: TBlock; AVersion: Double; const AUnknown: TArray<string>; AMask: Integer): Integer;
    function Evaluate(const APart: TPart; AVersion: Double; const AUnknown: TArray<string>; AMask: Integer):
      TConditionValue;
    function UnknownNames(ABlock: TBlock): TArray<string>;
    function Render(AFrom, ATill: Integer; AChildren: TObjectList<TBlock>): string;
    function RenderKept(ABlock: TBlock): string;
    procedure Collect(ABlocks: TObjectList<TBlock>; ANested: Boolean; AList: TList<TObsoleteBranch>);
  public
    constructor Create(const AText: string; const AVersions: TArray<Double>);
    destructor Destroy; override;
    function Find: TArray<TObsoleteBranch>;
    function Resolve: string;
  end;

const
  cOpeners: array[0..3] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT');
  cClosers: array[0..1] of string = ('IFEND', 'ENDIF');

{ TBlock }

constructor TBlock.Create;
begin
  inherited Create;
  Parts := TList<TPart>.Create;
  Children := TObjectList<TBlock>.Create(True);
  CloseTill := -1;
  Kept := -1;
end;

destructor TBlock.Destroy;
begin
  Children.Free;
  Parts.Free;
  inherited Destroy;
end;

function TBlock.Start: Integer;
begin
  Result := Parts[0].From;
end;

{ TBranchRun }

constructor TBranchRun.Create(const AText: string; const AVersions: TArray<Double>);
var
  mIndex: Integer;
  mStarts: TList<Integer>;
begin
  inherited Create;
  FText := AText;
  FVersions := AVersions;
  FRoots := TObjectList<TBlock>.Create(True);
  mStarts := TList<Integer>.Create;
  try
    mStarts.Add(0);
    for mIndex := 1 to Length(AText) do
    begin
      if AText[mIndex] = #10 then
      begin
        mStarts.Add(mIndex);
      end;
    end;
    FLineStarts := mStarts.ToArray;
  finally
    mStarts.Free;
  end;
  Build;
  for mIndex := 0 to FRoots.Count - 1 do
  begin
    Decide(FRoots[mIndex]);
  end;
end;

destructor TBranchRun.Destroy;
begin
  FRoots.Free;
  inherited Destroy;
end;

function TBranchRun.PositionOf(AOffset: Integer): TTextPosition;
var
  mLow, mHigh, mMiddle: Integer;
begin
  mLow := 0;
  mHigh := High(FLineStarts);
  while mLow < mHigh do
  begin
    mMiddle := (mLow + mHigh + 1) div 2;
    if FLineStarts[mMiddle] <= AOffset then
    begin
      mLow := mMiddle;
    end
    else
    begin
      mHigh := mMiddle - 1;
    end;
  end;
  Result := TTextPosition.Create(mLow, AOffset - FLineStarts[mLow]);
end;

function TBranchRun.RangeOf(AFrom, ATill: Integer): TTextRange;
begin
  Result := TTextRange.Create(PositionOf(AFrom), PositionOf(ATill));
end;

/// <summary>Beginn der Zeile von AOffset (ab 0).</summary>
function TBranchRun.LineStart(AOffset: Integer): Integer;
begin
  Result := FLineStarts[PositionOf(AOffset).Line];
end;

/// <summary>Ende der Zeile von AOffset einschließlich ihres Zeilenumbruchs (ab 0).</summary>
function TBranchRun.LineEnd(AOffset: Integer): Integer;
var
  mLine: Integer;
begin
  mLine := PositionOf(AOffset).Line;
  if mLine < High(FLineStarts) then
  begin
    Result := FLineStarts[mLine + 1];
  end
  else
  begin
    Result := Length(FText);
  end;
end;

function TBranchRun.MakePart(const AToken: TPascalToken; const ADirective: string; AKind: TPartKind): TPart;
var
  mName, mBody, mSymbol: string;
  mNames: TArray<string>;
  mStarts: TArray<Integer>;
  mOffset: Integer;
begin
  Result := Default(TPart);
  Result.Kind := AKind;
  Result.Start := AToken.Offset;
  Result.Stop := AToken.Offset + Length(AToken.Text);
  TConditionalScanner.Split(ADirective, mName, mNames, mStarts);
  Result.DirectiveName := mName;
  Result.Names := nil;
  for mSymbol in mNames do
  begin
    Result.Names := Result.Names + [UpperCase(mSymbol)];
  end;
  mBody := TConditionalScanner.Body(ADirective, mOffset);
  Result.Condition := Trim(Copy(mBody, Length(mName) + 1, MaxInt));
  if (mName = 'IFDEF') and (Length(Result.Names) > 0) then
  begin
    Result.Expression := 'Defined(' + Result.Names[0] + ')';
  end
  else if (mName = 'IFNDEF') and (Length(Result.Names) > 0) then
  begin
    Result.Expression := 'not Defined(' + Result.Names[0] + ')';
  end
  else if (mName = 'IF') or (mName = 'ELSEIF') then
  begin
    Result.Expression := Result.Condition;
  end;
  // Steht die Direktive allein in ihrer Zeile, gehört die Zeile dazu.
  Result.From := Result.Start;
  Result.Till := Result.Stop;
  if Trim(Copy(FText, LineStart(Result.Start) + 1, Result.Start - LineStart(Result.Start))) = '' then
  begin
    if Trim(Copy(FText, Result.Stop + 1, LineEnd(Result.Stop - 1) - Result.Stop)) = '' then
    begin
      Result.From := LineStart(Result.Start);
      Result.Till := LineEnd(Result.Stop - 1);
    end;
  end;
end;

procedure TBranchRun.Build;
var
  mToken: TPascalToken;
  mName: string;
  mBlock: TBlock;
  mStack: TList<TBlock>;
  mNames: TArray<string>;
  mStarts: TArray<Integer>;
  mPart: TPart;
begin
  mStack := TList<TBlock>.Create;
  try
    for mToken in TPascalLexer.Tokenize(FText) do
    begin
      if (mToken.Kind <> TPascalTokenKind.Directive) or not mToken.Terminated then
      begin
        Continue;
      end;
      TConditionalScanner.Split(mToken.Text, mName, mNames, mStarts);
      if MatchStr(mName, cOpeners) then
      begin
        mBlock := TBlock.Create;
        mBlock.Parts.Add(MakePart(mToken, mToken.Text, TPartKind.Opening));
        if mStack.Count > 0 then
        begin
          mStack.Last.Children.Add(mBlock);
        end
        else
        begin
          FRoots.Add(mBlock);
        end;
        mStack.Add(mBlock);
      end
      else if (mStack.Count > 0) and ((mName = 'ELSEIF') or (mName = 'ELSE')) then
      begin
        mPart := MakePart(mToken, mToken.Text, TPartKind.Fallback);
        if mName = 'ELSEIF' then
        begin
          mPart.Kind := TPartKind.Alternative;
        end;
        mStack.Last.Parts.Add(mPart);
      end
      else if (mStack.Count > 0) and MatchStr(mName, cClosers) then
      begin
        mPart := MakePart(mToken, mToken.Text, TPartKind.Closing);
        mStack.Last.CloseTill := mPart.Till;
        mStack.Last.Parts.Add(mPart);
        mStack.Delete(mStack.Count - 1);
      end;
    end;
  finally
    mStack.Free;
  end;
end;

/// <summary>Symbole in den Bedingungen von ABlock, die nicht von der Compilerversion abhängen (Großschreibung,
/// ohne Doppelte).</summary>
function TBranchRun.UnknownNames(ABlock: TBlock): TArray<string>;
var
  mList: TList<string>;
  mPart: TPart;
  mName: string;
  mValue: Boolean;
begin
  mList := TList<string>.Create;
  try
    for mPart in ABlock.Parts do
    begin
      for mName in mPart.Names do
      begin
        if not TSupportedVersions.SymbolValue(mName, 0, mValue) and not mList.Contains(mName) then
        begin
          mList.Add(mName);
        end;
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function TBranchRun.Evaluate(const APart: TPart; AVersion: Double; const AUnknown: TArray<string>; AMask: Integer):
  TConditionValue;
var
  mDefines: TDictionary<string, Boolean>;
  mSettings: TExpressionSettings;
  mEvaluator: TExpressionEvaluator;
  mName: string;
  mValue: Boolean;
  mIndex: Integer;
begin
  mDefines := TDictionary<string, Boolean>.Create;
  try
    for mName in APart.Names do
    begin
      if TSupportedVersions.SymbolValue(mName, AVersion, mValue) and mValue then
      begin
        mDefines.AddOrSetValue(mName, True);
      end;
    end;
    for mIndex := 0 to High(AUnknown) do
    begin
      if (AMask and (1 shl mIndex)) <> 0 then
      begin
        mDefines.AddOrSetValue(AUnknown[mIndex], True);
      end;
    end;
    mSettings := Default(TExpressionSettings);
    mSettings.CompilerVersion := AVersion;
    mSettings.RTLVersion := AVersion;
    mSettings.AnyUpdate := True;
    mEvaluator := TExpressionEvaluator.Create(mSettings, mDefines);
    try
      try
        Result := mEvaluator.Evaluate(APart.Expression);
      except
        on EPreprocessorExpression do
        begin
          Result := TConditionValue.Unknown;
        end;
      end;
    finally
      mEvaluator.Free;
    end;
  finally
    mDefines.Free;
  end;
end;

/// <summary>Gewählter Teil von ABlock für eine Version und eine Belegung; -1 = keiner, -2 = unbestimmt.</summary>
function TBranchRun.Selected(ABlock: TBlock; AVersion: Double; const AUnknown: TArray<string>; AMask: Integer):
  Integer;
const
  cUndetermined = -2;
var
  mIndex: Integer;
  mPart: TPart;
  mValue: TConditionValue;
begin
  for mIndex := 0 to ABlock.Parts.Count - 1 do
  begin
    mPart := ABlock.Parts[mIndex];
    if mPart.Kind = TPartKind.Closing then
    begin
      // Die schließende Direktive: kein Teil gewählt.
      Break;
    end;
    if mPart.Kind = TPartKind.Fallback then
    begin
      Exit(mIndex);
    end;
    if mPart.Expression = '' then
    begin
      Exit(cUndetermined);
    end;
    mValue := Evaluate(mPart, AVersion, AUnknown, AMask);
    if mValue = TConditionValue.Unknown then
    begin
      Exit(cUndetermined);
    end;
    if mValue = TConditionValue.Yes then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TBranchRun.Decide(ABlock: TBlock);
var
  mUnknown: TArray<string>;
  mVersion: Double;
  mMask, mSelected, mKept: Integer;
  mFirst: Boolean;
  mIndex: Integer;
begin
  for mIndex := 0 to ABlock.Children.Count - 1 do
  begin
    Decide(ABlock.Children[mIndex]);
  end;
  // Ein Block ohne schließende Direktive (unvollständiger Code) bleibt, wie er ist.
  if ABlock.CloseTill < 0 then
  begin
    Exit;
  end;
  mUnknown := UnknownNames(ABlock);
  if Length(mUnknown) > TVersionBranches.cMaxUnknown then
  begin
    Exit;
  end;
  mFirst := True;
  mKept := -1;
  for mVersion in FVersions do
  begin
    for mMask := 0 to (1 shl Length(mUnknown)) - 1 do
    begin
      mSelected := Selected(ABlock, mVersion, mUnknown, mMask);
      if (mSelected < -1) or (not mFirst and (mSelected <> mKept)) then
      begin
        Exit;
      end;
      mKept := mSelected;
      mFirst := False;
    end;
  end;
  ABlock.Obsolete := not mFirst;
  ABlock.Kept := mKept;
end;

/// <summary>Text von AFrom bis ATill, die Zweige aus AChildren darin ersetzt: veraltete durch ihren gewählten Teil,
/// die anderen Zweige mit ersetzten Kindern.</summary>
function TBranchRun.Render(AFrom, ATill: Integer; AChildren: TObjectList<TBlock>): string;
var
  mBuilder: TStringBuilder;
  mPos, mIndex: Integer;
  mChild: TBlock;
begin
  mBuilder := TStringBuilder.Create;
  try
    mPos := AFrom;
    for mIndex := 0 to AChildren.Count - 1 do
    begin
      mChild := AChildren[mIndex];
      if (mChild.Start < AFrom) or (mChild.CloseTill > ATill) or (mChild.CloseTill < 0) then
      begin
        Continue;
      end;
      mBuilder.Append(Copy(FText, mPos + 1, mChild.Start - mPos));
      if mChild.Obsolete then
      begin
        mBuilder.Append(RenderKept(mChild));
      end
      else
      begin
        mBuilder.Append(Render(mChild.Start, mChild.CloseTill, mChild.Children));
      end;
      mPos := mChild.CloseTill;
    end;
    mBuilder.Append(Copy(FText, mPos + 1, ATill - mPos));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>Gewählter Teil eines veralteten Blocks ohne Direktiven.</summary>
function TBranchRun.RenderKept(ABlock: TBlock): string;
begin
  if ABlock.Kept < 0 then
  begin
    Exit('');
  end;
  Result := Render(ABlock.Parts[ABlock.Kept].Till, ABlock.Parts[ABlock.Kept + 1].From, ABlock.Children);
end;

procedure TBranchRun.Collect(ABlocks: TObjectList<TBlock>; ANested: Boolean; AList: TList<TObsoleteBranch>);
var
  mBlock: TBlock;
  mBranch: TObsoleteBranch;
begin
  for mBlock in ABlocks do
  begin
    if mBlock.Obsolete then
    begin
      mBranch := Default(TObsoleteBranch);
      mBranch.Opening := RangeOf(mBlock.Parts[0].Start, mBlock.Parts[0].Stop);
      mBranch.Block := RangeOf(mBlock.Start, mBlock.CloseTill);
      mBranch.Condition := mBlock.Parts[0].Condition;
      mBranch.Directive := Copy(FText, mBlock.Parts[0].Start + 1, mBlock.Parts[0].Stop - mBlock.Parts[0].Start);
      mBranch.Replacement := RenderKept(mBlock);
      mBranch.Kept := mBlock.Kept;
      mBranch.Nested := ANested;
      AList.Add(mBranch);
    end;
    Collect(mBlock.Children, ANested or mBlock.Obsolete, AList);
  end;
end;

function TBranchRun.Find: TArray<TObsoleteBranch>;
var
  mList: TList<TObsoleteBranch>;
begin
  mList := TList<TObsoleteBranch>.Create;
  try
    Collect(FRoots, False, mList);
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

function TBranchRun.Resolve: string;
begin
  Result := Render(0, Length(FText), FRoots);
end;

{ TVersionBranches }

class function TVersionBranches.Find(const AText: string; const AVersions: TArray<Double>): TArray<TObsoleteBranch>;
var
  mRun: TBranchRun;
begin
  mRun := TBranchRun.Create(AText, AVersions);
  try
    Result := mRun.Find;
  finally
    mRun.Free;
  end;
end;

class function TVersionBranches.Resolve(const AText: string; const AVersions: TArray<Double>): string;
var
  mRun: TBranchRun;
begin
  mRun := TBranchRun.Create(AText, AVersions);
  try
    Result := mRun.Resolve;
  finally
    mRun.Free;
  end;
end;

end.
