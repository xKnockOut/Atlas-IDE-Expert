unit Rules.Builtin.ProjectSourceLayout;

// Aufbau der .dpr, den die IDE beim Pflegen der Projektquelle erwartet (project-source-layout, #3126, Teil von
// #90). Die IDE schreibt uses-Liste, Formular-Kommentare und CreateForm-Aufrufe selbst um und verliert dabei,
// was sie nicht versteht. Fälle (Option cases, Vorgabe alle):
//   name         Projektname hinter program/library weicht vom Dateinamen ab (still, wenn der Dateiname kein
//                gültiger Bezeichner ist; die IDE bildet daraus dann auch keinen Namen).
//   resource     {$R *.res} bzw. eine eigene .res fehlt (keine Versionsinfo, kein Symbol).
//   initialize   Application.Initialize fehlt oder steht nach dem ersten Application.CreateForm; nur
//                VCL/FMX-Programme, nicht Bibliotheken (DLL mit Formularen), Dienste (Vcl.SvcMgr) und
//                DUnitX-Runner.
//   single-uses  Projekteintrag X in '…' in einer zweiten uses-Klausel; die IDE pflegt nur die erste.
// Code zwischen den CreateForm-Aufrufen und {$IFDEF} mitten in der uses-Liste warten auf den Nachweis in der
// IDE (Abnahme des Issues). Nur projektweit (nicht live), nur .dpr mit program oder library; inaktive Zweige
// zählen nicht. Schnellkorrekturen für Name, Ressource (sicher) und Initialize.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cProjectSourceLayoutRuleId = 'project-source-layout';

type
  TProjectSourceLayoutRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Meldet project-source-layout in ARegistry an.</summary>
procedure RegisterProjectSourceLayoutRules(ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Text.Lines,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TSourceLayoutText = (Title, NameDiffers, NameFix, ResourceMissing, ResourceFix, InitializeMissing,
    InitializeLate, InitializeFix, SecondUses);

const
  cTexts: array[TSourceLayoutText] of TAtlasText = (
    (De: 'Projektquelle (.dpr) weicht vom Aufbau ab, den die IDE erwartet.';
     En: 'Project source (.dpr) deviates from the layout the IDE expects.'),
    (De: 'Projektname "%s" weicht vom Dateinamen "%s" ab.'; En: 'Project name "%s" differs from the file name "%s".'),
    (De: 'Projektname in "%s" ändern'; En: 'Rename the project to "%s"'),
    (De: '{$R *.res} fehlt: keine Versionsinfo und kein Symbol.';
     En: '{$R *.res} is missing: no version info and no icon.'),
    (De: '{$R *.res} ergänzen'; En: 'Add {$R *.res}'),
    (De: 'Application.Initialize fehlt.'; En: 'Application.Initialize is missing.'),
    (De: 'Application.Initialize steht nach dem ersten Application.CreateForm.';
     En: 'Application.Initialize comes after the first Application.CreateForm.'),
    (De: 'Application.Initialize vor das erste CreateForm setzen';
     En: 'Place Application.Initialize before the first CreateForm'),
    (De: 'Projekteintrag "%s" steht in einer zweiten uses-Klausel; die IDE pflegt nur die erste.';
     En: 'Project entry "%s" is in a second uses clause; the IDE maintains only the first.'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Eine Prüfung: aktive Token, Code-Token (ohne Kommentare und Direktiven), Zeilen und Hauptblock.
  /// </summary>
  TSourceLayoutCheck = record
    Tokens: TArray<TPascalToken>;
    Code: TArray<TPascalToken>;
    Lines: TArray<string>;
    LineBreak: string;
    /// <summary>Index des begin des Hauptblocks in Code; -1 ohne.</summary>
    Main: Integer;
    Report: IRuleReport;
    procedure CheckName(const AFileName: string);
    procedure CheckResource;
    procedure CheckInitialize;
    procedure CheckSingleUses;
    function HeadRange: TTextRange;
  end;

function IsWord(const AToken: TPascalToken; const AWord: string): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    SameText(AToken.Text, AWord);
end;

/// <summary>Ist ATokens[AIndex] der Anfang von Application.AName?</summary>
function IsApplicationCall(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AName: string): Boolean;
begin
  Result := (AIndex + 2 <= High(ATokens)) and IsWord(ATokens[AIndex], 'Application') and
    ATokens[AIndex + 1].IsSymbol('.') and IsWord(ATokens[AIndex + 2], AName);
end;

/// <summary>Erstes Wort program oder library?</summary>
function IsProgramOrLibrary(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if mToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword] then
    begin
      Exit(SameText(mToken.Text, 'program') or SameText(mToken.Text, 'library'));
    end;
  end;
  Result := False;
end;

/// <summary>Öffnet das Schlüsselwort einen Block, den ein end schließt?</summary>
function OpensBlock(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsKeyword('begin') or AToken.IsKeyword('try') or AToken.IsKeyword('case') or
    AToken.IsKeyword('asm');
end;

/// <summary>Index des begin des Hauptblocks (das letzte begin auf oberster Ebene); -1 ohne.</summary>
function MainBegin(const ATokens: TArray<TPascalToken>): Integer;
var
  mIndex, mDepth: Integer;
begin
  Result := -1;
  mDepth := 0;
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].Kind <> TPascalTokenKind.Keyword then
    begin
      Continue;
    end;
    if OpensBlock(ATokens[mIndex]) then
    begin
      if (mDepth = 0) and ATokens[mIndex].IsKeyword('begin') then
      begin
        Result := mIndex;
      end;
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsKeyword('end') and (mDepth > 0) then
    begin
      Dec(mDepth);
    end;
  end;
end;

/// <summary>Ist ADirective ({$R …}, (*$RESOURCE …*)) eine Ressource mit .res?</summary>
function IsResourceDirective(const ADirective: string): Boolean;
var
  mText: string;
begin
  mText := UpperCase(ADirective);
  if StartsText('(*$', mText) then
  begin
    mText := Copy(mText, 4, MaxInt);
  end
  else
  begin
    mText := Copy(mText, 3, MaxInt);
  end;
  // Direktivwort R oder RESOURCE, danach Leerraum; auch eine eigene .res ({$R 'Symbol.res'}) gilt.
  Result := (StartsText('R ', mText) or StartsText('R'#9, mText) or StartsText('RESOURCE ', mText) or
    StartsText('RESOURCE'#9, mText)) and ContainsText(mText, '.RES');
end;

function HasResource(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Directive) and IsResourceDirective(mToken.Text) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Bindet AReferences einen Dienst oder DUnitX ein (dann prüft initialize nicht)?</summary>
function IsServiceOrTestRunner(const AReferences: TArray<TUsesReference>): Boolean;
var
  mReference: TUsesReference;
begin
  for mReference in AReferences do
  begin
    if SameText(mReference.Name, 'Vcl.SvcMgr') or SameText(mReference.Name, 'SvcMgr') or
      StartsText('DUnitX.', mReference.Name) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>VCL- oder FMX-Programm: program (keine Bibliothek), Forms im uses oder ein CreateForm; Dienste und
/// DUnitX-Runner nicht.</summary>
function IsFormsApplication(const AReferences: TArray<TUsesReference>; const ACode: TArray<TPascalToken>): Boolean;
var
  mReference: TUsesReference;
  mIndex: Integer;
begin
  if not IsWord(ACode[0], 'program') or IsServiceOrTestRunner(AReferences) then
  begin
    Exit(False);
  end;
  for mReference in AReferences do
  begin
    if SameText(mReference.Name, 'Vcl.Forms') or SameText(mReference.Name, 'FMX.Forms') or
      SameText(mReference.Name, 'Forms') then
    begin
      Exit(True);
    end;
  end;
  for mIndex := 0 to High(ACode) do
  begin
    if IsApplicationCall(ACode, mIndex, 'CreateForm') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function Indent(const ALine: string): string;
begin
  Result := Copy(ALine, 1, Length(ALine) - Length(TrimLeft(ALine)));
end;

function IsIdentifierPart(const APart: string): Boolean;
var
  mIndex: Integer;
begin
  if (APart = '') or not (APart[1].IsLetter or (APart[1] = '_')) then
  begin
    Exit(False);
  end;
  for mIndex := 2 to Length(APart) do
  begin
    if not (APart[mIndex].IsLetterOrDigit or (APart[mIndex] = '_')) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Jeder durch Punkte getrennte Teil ein Bezeichner (Buchstabe oder _ vorn, dann auch Ziffern)?</summary>
function IsValidQualifiedName(const AName: string): Boolean;
var
  mPart: string;
begin
  for mPart in AName.Split(['.']) do
  begin
    if not IsIdentifierPart(mPart) then
    begin
      Exit(False);
    end;
  end;
  Result := (AName <> '') and not AName.EndsWith('.');
end;

{ TSourceLayoutCheck }

function TSourceLayoutCheck.HeadRange: TTextRange;
begin
  Result := TTextRange.Create(Tokens[0].StartPos, Tokens[0].EndPos);
end;

procedure TSourceLayoutCheck.CheckName(const AFileName: string);
var
  mLast: Integer;
  mName, mFile: string;
  mRange: TTextRange;
begin
  mLast := 1;
  mName := '';
  while (mLast <= High(Code)) and ((Code[mLast].Kind = TPascalTokenKind.Identifier) or Code[mLast].IsSymbol('.')) do
  begin
    mName := mName + Code[mLast].Text;
    Inc(mLast);
  end;
  Dec(mLast);
  mFile := ChangeFileExt(ExtractFileName(AFileName), '');
  if (mName = '') or SameText(mName, mFile) or not IsValidQualifiedName(mFile) then
  begin
    Exit;
  end;
  mRange := TTextRange.Create(Code[1].StartPos, Code[mLast].EndPos);
  Report.Add(mRange, cTexts[TSourceLayoutText.NameDiffers].Fmt([mName, mFile]),
    TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TSourceLayoutText.NameFix].Fmt([mFile]),
    TArray<TTextEdit>.Create(TTextEdit.Create(mRange, mFile)))));
end;

procedure TSourceLayoutCheck.CheckResource;
var
  mLine: Integer;
  mEdit: TTextEdit;
begin
  if HasResource(Tokens) then
  begin
    Exit;
  end;
  if Main < 0 then
  begin
    Report.Add(HeadRange, cTexts[TSourceLayoutText.ResourceMissing].Text);
    Exit;
  end;
  mLine := Code[Main].StartPos.Line;
  mEdit := TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, 0), '{$R *.res}' + LineBreak + LineBreak);
  Report.Add(HeadRange, cTexts[TSourceLayoutText.ResourceMissing].Text,
    TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TSourceLayoutText.ResourceFix].Text,
    TArray<TTextEdit>.Create(mEdit), True)));
end;

procedure TSourceLayoutCheck.CheckInitialize;
var
  mIndex, mInit, mCreate, mLine: Integer;
  mInsert: TTextEdit;
  mFixes: TArray<TRuleFix>;
begin
  mInit := -1;
  mCreate := -1;
  for mIndex := Main to High(Code) do
  begin
    if (mInit < 0) and IsApplicationCall(Code, mIndex, 'Initialize') then
    begin
      mInit := mIndex;
    end;
    if (mCreate < 0) and IsApplicationCall(Code, mIndex, 'CreateForm') then
    begin
      mCreate := mIndex;
    end;
  end;
  if (mInit >= 0) and ((mCreate < 0) or (mInit < mCreate)) then
  begin
    Exit;
  end;
  // Einfügen vor dem ersten CreateForm (mit dessen Einrückung), sonst als erste Zeile des Hauptblocks.
  if mCreate >= 0 then
  begin
    mLine := Code[mCreate].StartPos.Line;
    mInsert := TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, 0),
      Indent(Lines[mLine]) + 'Application.Initialize;' + LineBreak);
  end
  else
  begin
    mLine := Code[Main].StartPos.Line + 1;
    mInsert := TTextEdit.Create(TTextRange.Create(mLine, 0, mLine, 0), '  Application.Initialize;' + LineBreak);
  end;
  if mInit < 0 then
  begin
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TSourceLayoutText.InitializeFix].Text,
      TArray<TTextEdit>.Create(mInsert)));
    Report.Add(TTextRange.Create(Code[Main].StartPos, Code[Main].EndPos),
      cTexts[TSourceLayoutText.InitializeMissing].Text, mFixes);
    Exit;
  end;
  // Verschieben nur, wenn der Aufruf allein auf seiner Zeile steht.
  mFixes := nil;
  mLine := Code[mInit].StartPos.Line;
  if (mLine < High(Lines)) and SameText(Trim(Lines[mLine]), 'Application.Initialize;') then
  begin
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TSourceLayoutText.InitializeFix].Text,
      TArray<TTextEdit>.Create(mInsert, TTextEdit.Create(TTextRange.Create(mLine, 0, mLine + 1, 0), ''))));
  end;
  Report.Add(TTextRange.Create(Code[mInit].StartPos, Code[mInit + 2].EndPos),
    cTexts[TSourceLayoutText.InitializeLate].Text, mFixes);
end;

procedure TSourceLayoutCheck.CheckSingleUses;
var
  mIndex, mClause, mStart, mStop: Integer;
  mInClause: Boolean;
  mName: string;
begin
  mClause := 0;
  mInClause := False;
  mStart := -1;
  mStop := -1;
  mName := '';
  for mIndex := 0 to High(Code) do
  begin
    if IsWord(Code[mIndex], 'uses') then
    begin
      Inc(mClause);
      mInClause := True;
      mStart := -1;
    end
    else if not mInClause then
    begin
      Continue;
    end
    else if Code[mIndex].IsSymbol(',') or Code[mIndex].IsSymbol(';') then
    begin
      mInClause := not Code[mIndex].IsSymbol(';');
      mStart := -1;
    end
    else if IsWord(Code[mIndex], 'in') then
    begin
      if (mClause >= 2) and (mStart >= 0) then
      begin
        Report.Add(TTextRange.Create(Code[mStart].StartPos, Code[mStop].EndPos),
          cTexts[TSourceLayoutText.SecondUses].Fmt([mName]));
      end;
      mStart := -1;
    end
    else if (Code[mIndex].Kind = TPascalTokenKind.Identifier) or Code[mIndex].IsSymbol('.') then
    begin
      if mStart < 0 then
      begin
        mStart := mIndex;
        mName := '';
      end;
      mStop := mIndex;
      mName := mName + Code[mIndex].Text;
    end;
  end;
end;

{ TProjectSourceLayoutRule }

function TProjectSourceLayoutRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cProjectSourceLayoutRuleId, TRuleSeverity.Hint,
    cTexts[TSourceLayoutText.Title].Text);
end;

function CodeTokens(const ATokens: TArray<TPascalToken>): TArray<TPascalToken>;
var
  mToken: TPascalToken;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATokens));
  mCount := 0;
  for mToken in ATokens do
  begin
    if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) then
    begin
      Result[mCount] := mToken;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Alle Fälle der Option cases (Vorgabe).</summary>
function AllCases: TArray<string>;
begin
  Result := TArray<string>.Create('name', 'resource', 'initialize', 'single-uses');
end;

procedure TProjectSourceLayoutRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TSourceLayoutCheck;
  mCases: TArray<string>;
begin
  if AContext.Live or (AContext.Tree = nil) or not SameText(ExtractFileExt(AContext.FileName), '.dpr') then
  begin
    Exit;
  end;
  mCheck := Default(TSourceLayoutCheck);
  mCheck.Tokens := TPascalUses.ActiveTokens(AContext.Tree.Tokens, AContext.InactiveRanges);
  if not IsProgramOrLibrary(mCheck.Tokens) then
  begin
    Exit;
  end;
  mCheck.Code := CodeTokens(mCheck.Tokens);
  mCheck.LineBreak := TTextLines.LineBreakOf(AContext.Text);
  mCheck.Lines := AContext.Text.Split([mCheck.LineBreak]);
  mCheck.Main := MainBegin(mCheck.Code);
  mCheck.Report := AReport;
  mCases := TRuleOptions.Strings(AContext.Options, 'cases', AllCases);
  if IndexText('name', mCases) >= 0 then
  begin
    mCheck.CheckName(AContext.FileName);
  end;
  if IndexText('resource', mCases) >= 0 then
  begin
    mCheck.CheckResource;
  end;
  if (IndexText('initialize', mCases) >= 0) and (mCheck.Main >= 0) and
    IsFormsApplication(TPascalUses.References(mCheck.Tokens), mCheck.Code) then
  begin
    mCheck.CheckInitialize;
  end;
  if IndexText('single-uses', mCases) >= 0 then
  begin
    mCheck.CheckSingleUses;
  end;
end;

procedure RegisterProjectSourceLayoutRules(ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TProjectSourceLayoutRule.Create);
end;

end.
