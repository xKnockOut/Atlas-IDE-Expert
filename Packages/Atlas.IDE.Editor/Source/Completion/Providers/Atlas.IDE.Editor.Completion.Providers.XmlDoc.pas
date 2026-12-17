/// <summary>XMLDoc-Tags in ///-Kommentaren als Datenquelle der Vervollständigung, lokal ohne Server.</summary>
/// <remarks>
/// XMLDoc-Tags in ///-Kommentaren (#435): Nach "/// &lt;" schlägt Atlas die Tags
/// vor, bei &lt;param&gt; je Parameter der folgenden Deklaration einen Eintrag,
/// &lt;returns&gt; nur bei Funktionen. Lokal, ohne Server. Der Einfügetext markiert
/// mit "$0", wo der Cursor danach steht (zwischen den Tags).</remarks>
unit Atlas.IDE.Editor.Completion.Providers.XmlDoc;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Internals.Async;

type
  TAtlasXmlDoc = class
  public
    /// <summary>Steht der Cursor nach "/// &lt;" (ggf. mit angefangenem Tag)? ALineBefore: Zeile bis zum
    /// Cursor.</summary>
    class function IsTagContext(const ALineBefore: string): Boolean; static;
    /// <summary>Deklaration nach der Zeile ALine (0-basiert): die nächsten Zeilen ohne ///, bis ";"
    /// außerhalb von Klammern; '' ohne.</summary>
    class function FollowingDeclaration(const AText: string; ALine: Integer): string; static;
    /// <summary>Parameternamen einer Deklaration in Reihenfolge.</summary>
    class function ParamNames(const ADeclaration: string): TArray<string>; static;
    /// <summary>Vorschläge für ADeclaration.</summary>
    class function TagItems(const ADeclaration: string): TAtlasCompletionItems; static;
  end;

  TAtlasXmlDocCompletionProvider = class(TAtlasAsyncCompletionProvider)
  public
    /// <summary>Name der Quelle für die Sicherung (#493) und ihre Meldungen, in der Sprache der Oberfläche.
    /// </summary>
    class function ProviderTitle: string; static;
    /// <summary>Quelle mit dem Namen ProviderTitle.</summary>
    constructor Create;
  protected
    function Fetch(const AContext: TAtlasContext; AData: TObject; const ACancelled: TAtlasCancelledFunc;
      const AEmit: TAtlasEmitProc; out AState: TAtlasFetchState): TAtlasCompletionItems; override;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Classes,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TXmlDocText = (CompletionXMLDoc);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TXmlDocText] of string = (
    ('Vervollständigung (XMLDoc)'),
    ('Completion (XMLDoc)'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TXmlDocText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

function Lines(const AText: string): TArray<string>;
begin
  Result := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
end;

function Tag(const AName, AInsert: string; ARank: Integer): TAtlasCompletionItem;
begin
  Result := Default(TAtlasCompletionItem);
  Result.Name := AName;
  Result.InsertText := AInsert;
  Result.Kind := TAtlasItemKind.XmlDocTag;
  Result.Rank := ARank;
  Result.UnitUsed := True;
end;

{ TAtlasXmlDoc }

class function TAtlasXmlDoc.IsTagContext(const ALineBefore: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if not TrimLeft(ALineBefore).StartsWith('///') then
  begin
    Exit;
  end;
  // Angefangenen Tagnamen überspringen, dann muss "<" stehen.
  mIndex := Length(ALineBefore);
  while (mIndex > 0) and CharInSet(ALineBefore[mIndex], ['A'..'Z', 'a'..'z']) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex > 0) and (ALineBefore[mIndex] = '<');
end;

class function TAtlasXmlDoc.FollowingDeclaration(const AText: string; ALine: Integer): string;
const
  // So weit sucht die Deklaration unter dem Kommentar.
  cLookAhead = 12;
var
  mAll: TArray<string>;
  mIndex, mDepth, mPosition: Integer;
  mLine: string;
begin
  Result := '';
  mAll := Lines(AText);
  mDepth := 0;
  for mIndex := ALine + 1 to Min(High(mAll), ALine + cLookAhead) do
  begin
    mLine := Trim(mAll[mIndex]);
    if mLine.StartsWith('///') or ((Result = '') and ((mLine = '') or mLine.StartsWith('['))) then
    begin
      Continue;
    end;
    Result := Result + ' ' + mLine;
    for mPosition := 1 to Length(mLine) do
      case mLine[mPosition] of
        '(': Inc(mDepth);
        ')': Dec(mDepth);
        ';':
          if mDepth <= 0 then
          begin
            Exit(Trim(Result));
          end;
      end;
  end;
  Result := Trim(Result);
end;

/// <summary>Text zwischen der ersten "(" in ADeclaration und der passenden ")"; '' ohne Klammer.</summary>
function ParameterList(const ADeclaration: string): string;
var
  mOpen, mClose, mDepth: Integer;
begin
  Result := '';
  mOpen := Pos('(', ADeclaration);
  if mOpen = 0 then
  begin
    Exit;
  end;
  mClose := mOpen;
  mDepth := 0;
  repeat
    case ADeclaration[mClose] of
      '(': Inc(mDepth);
      ')': Dec(mDepth);
    end;
    Inc(mClose);
  until (mDepth = 0) or (mClose > Length(ADeclaration));
  Result := Copy(ADeclaration, mOpen + 1, mClose - mOpen - 2);
end;

/// <summary>Namen einer Parametergruppe: "const A, B: string = ''" → A, B.</summary>
function GroupNames(const AGroup: string): TArray<string>;
var
  mNames, mName: string;
begin
  Result := nil;
  mNames := AGroup;
  if Pos(':', mNames) > 0 then
  begin
    mNames := Copy(mNames, 1, Pos(':', mNames) - 1);
  end;
  mNames := Trim(mNames);
  for mName in ['const ', 'var ', 'out ', 'constref '] do
  begin
    if StartsText(mName, mNames) then
    begin
      mNames := Trim(Copy(mNames, Length(mName) + 1, MaxInt));
    end;
  end;
  for mName in mNames.Split([',']) do
  begin
    if Trim(mName) <> '' then
    begin
      Result := Result + [Trim(mName)];
    end;
  end;
end;

class function TAtlasXmlDoc.ParamNames(const ADeclaration: string): TArray<string>;
var
  mGroup: string;
begin
  Result := nil;
  for mGroup in ParameterList(ADeclaration).Split([';']) do
  begin
    Result := Result + GroupNames(mGroup);
  end;
end;

class function TAtlasXmlDoc.TagItems(const ADeclaration: string): TAtlasCompletionItems;
const
  cParamLabel = 'param name="%s"';
  cParamText = 'param name="%s">$0</param>';
  cFunction = 'function ';
  cClassFunction = 'class function ';
  // Weitere Tags hinter returns: Anzeige und eingefügter Text.
  cTrailing: array[0..6, 0..1] of string = (
    ('remarks', 'remarks>$0</remarks>'),
    ('exception cref=""', 'exception cref="$0"></exception>'),
    ('see cref=""', 'see cref="$0"/>'),
    ('value', 'value>$0</value>'),
    ('para', 'para>$0</para>'),
    ('c', 'c>$0</c>'),
    ('code', 'code>$0</code>'));
var
  mName: string;
  mRank, mIndex: Integer;
  mIsFunction: Boolean;
begin
  mRank := 0;
  Result := [Tag('summary', 'summary>$0</summary>', mRank)];
  for mName in ParamNames(ADeclaration) do
  begin
    Inc(mRank);
    Result := Result + [Tag(Format(cParamLabel, [mName]), Format(cParamText, [mName]), mRank)];
  end;
  mIsFunction := StartsText(cFunction, TrimLeft(ADeclaration)) or StartsText(cClassFunction, TrimLeft(ADeclaration));
  if mIsFunction then
  begin
    Result := Result + [Tag('returns', 'returns>$0</returns>', mRank + 1)];
  end;
  // Hinter returns, auch wenn es fehlt.
  Inc(mRank, 2);
  for mIndex := Low(cTrailing) to High(cTrailing) do
  begin
    Result := Result + [Tag(cTrailing[mIndex, 0], cTrailing[mIndex, 1], mRank + mIndex)];
  end;
end;

{ TAtlasXmlDocCompletionProvider }

constructor TAtlasXmlDocCompletionProvider.Create;
begin
  inherited Create;
  Name := ProviderTitle;
end;

function TAtlasXmlDocCompletionProvider.Fetch(const AContext: TAtlasContext; AData: TObject;
  const ACancelled: TAtlasCancelledFunc; const AEmit: TAtlasEmitProc;
    out AState: TAtlasFetchState): TAtlasCompletionItems;
var
  mAll: TArray<string>;
begin
  AState := Default(TAtlasFetchState);
  Result := nil;
  mAll := Lines(AContext.Text);
  if (AContext.Line < 0) or (AContext.Line > High(mAll)) then
  begin
    Exit;
  end;
  if not TAtlasXmlDoc.IsTagContext(Copy(mAll[AContext.Line], 1, AContext.Character)) then
  begin
    Exit;
  end;
  Result := TAtlasXmlDoc.TagItems(TAtlasXmlDoc.FollowingDeclaration(AContext.Text, AContext.Line));
end;

class function TAtlasXmlDocCompletionProvider.ProviderTitle: string;
begin
  Result := UiText(TXmlDocText.CompletionXMLDoc);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Completion.Providers.XmlDoc', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
