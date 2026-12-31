unit Editing.Internals.InvertBoolean.Protocol.Tests;

// Tests für „Boolean umkehren“ über das Protokoll (#715): Property samt Feld,
// Setter, default und Formular, Funktion mit Überschreibung, Parameter mit
// Standardwert, globale Variable mit Startwert, Abbruch bei Zugriffsfeldern
// und die Code-Aktion.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TInvertBooleanProtocolTests = class
  private
    FIndex: ISymbolIndex;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PropertyWithFieldSetterAndForm;
    [Test]
    procedure FunctionWithOverride;
    [Test]
    procedure ParameterWithDefault;
    [Test]
    procedure GlobalVariableGetsStartValue;
    [Test]
    procedure AccessorFieldIsRefused;
    [Test]
    procedure ActionFollowsSetting;
    [Test]
    procedure ReadsParameterModifiers;
    /// <summary>Eine Klassenvariable bekommt ihren Startwert nie im Konstruktor der Instanz (#4531).</summary>
    [Test]
    procedure ClassVariableOnlyWarnsWithoutClassConstructor;
    /// <summary>Mit class constructor steht der Startwert der Klassenvariablen dort und nur dort (#4531).</summary>
    [Test]
    procedure ClassVariableStartsInClassConstructor;
    /// <summary>Bei „A, B: Boolean“ geht kein Startwert an der Deklaration: nur Hinweis (#4591).</summary>
    [Test]
    procedure VariableOfListOnlyWarns;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.JsonRpc.Positions,
  Editing.Internals.InvertBoolean.Protocol,
  Atlas.Text.Json,
  Lsp.Edits.TestSupport,
  Editing.Internals.InvertBoolean.Protocol.Places,
  Editing.Internals.InvertBoolean.Protocol.Plan,
  Editing.Internals.InvertBoolean.Protocol.Shared,
  Editing.Internals.InvertBoolean.Protocol.Target;

const
  cPanelsFile = 'C:\P\Panels.pas';
  cMainFile = 'C:\P\Main.pas';
  cMainForm = 'C:\P\Main.dfm';
  cSharedFile = 'C:\P\Shared.pas';

  cUnitPanels =
    'unit Panels;'#10 +                                                                // 0
    'interface'#10 +                                                                   // 1
    'type'#10 +                                                                        // 2
    '  TFooPanel = class(TObject)'#10 +                                                // 3
    '  private'#10 +                                                                   // 4
    '    FHidden: Boolean;'#10 +                                                       // 5
    '    procedure SetHidden(const Value: Boolean);'#10 +                              // 6
    '  public'#10 +                                                                    // 7
    '    constructor Create;'#10 +                                                     // 8
    '    function IsEmpty: Boolean; virtual;'#10 +                                     // 9
    '    procedure Show(AQuick: Boolean = False);'#10 +                                // 10
    '  published'#10 +                                                                 // 11
    '    property Hidden: Boolean read FHidden write SetHidden default False;'#10 +    // 12
    '  end;'#10 +                                                                      // 13
    '  TBigPanel = class(TFooPanel)'#10 +                                              // 14
    '  public'#10 +                                                                    // 15
    '    function IsEmpty: Boolean; override;'#10 +                                    // 16
    '  end;'#10 +                                                                      // 17
    'var'#10 +                                                                         // 18
    '  Ready: Boolean;'#10 +                                                           // 19
    'implementation'#10 +                                                              // 20
    'constructor TFooPanel.Create;'#10 +
    'begin'#10 +
    '  inherited Create;'#10 +
    '  Ready := True;'#10 +
    'end;'#10 +
    'procedure TFooPanel.SetHidden(const Value: Boolean);'#10 +
    'begin'#10 +
    '  if FHidden = Value then'#10 +
    '    Exit;'#10 +
    '  FHidden := Value;'#10 +
    'end;'#10 +
    'function TFooPanel.IsEmpty: Boolean;'#10 +
    'begin'#10 +
    '  Result := True;'#10 +
    'end;'#10 +
    'procedure TFooPanel.Show(AQuick: Boolean);'#10 +
    'begin'#10 +
    '  if not AQuick then'#10 +
    '    SetHidden(False);'#10 +
    'end;'#10 +
    'function TBigPanel.IsEmpty: Boolean;'#10 +
    'begin'#10 +
    '  Result := inherited IsEmpty and not Ready;'#10 +
    'end;'#10 +
    'end.'#10;
  cUnitMain =
    'unit Main;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  Panels;'#10 +
    'procedure Run(P: TFooPanel);'#10 +
    'implementation'#10 +
    'procedure Run(P: TFooPanel);'#10 +
    'begin'#10 +
    '  P.Hidden := not P.IsEmpty;'#10 +
    '  if P.Hidden then'#10 +
    '    P.Show(True);'#10 +
    '  P.Show;'#10 +
    '  if Ready then'#10 +
    '    Log(''Hidden'');'#10 +
    'end;'#10 +
    'end.'#10;
  cUnitShared =
    'unit Shared;'#10 +                                                                // 0
    'interface'#10 +                                                                   // 1
    'type'#10 +                                                                        // 2
    '  TPlain = class'#10 +                                                            // 3
    '    class var Idle: Boolean;'#10 +                                                // 4
    '    constructor Create;'#10 +                                                     // 5
    '  end;'#10 +                                                                      // 6
    '  TStarted = class'#10 +                                                          // 7
    '    class var Asleep: Boolean;'#10 +                                              // 8
    '    class constructor Prepare;'#10 +                                              // 9
    '    constructor Create;'#10 +                                                     // 10
    '  end;'#10 +                                                                      // 11
    'var'#10 +                                                                         // 12
    '  Left, Right: Boolean;'#10 +                                                     // 13
    'implementation'#10 +                                                              // 14
    'constructor TPlain.Create;'#10'begin'#10'  inherited Create;'#10'end;'#10 +
    'class constructor TStarted.Prepare;'#10'begin'#10'  Log;'#10'end;'#10 +
    'constructor TStarted.Create;'#10'begin'#10'  inherited Create;'#10'end;'#10 +
    'end.'#10;
  cFormMain =
    'object Form1: TForm1'#10 +
    '  object Panel1: TFooPanel'#10 +
    '    Hidden = True'#10 +
    '  end'#10 +
    '  object Panel2: TBigPanel'#10 +
    '    Hidden = False'#10 +
    '  end'#10 +
    '  object Other1: TOther'#10 +
    '    Hidden = True'#10 +
    '  end'#10 +
    'end'#10;

function TextOf(const AFileName: string): string;
begin
  if SameText(AFileName, cPanelsFile) then
  begin
    Result := cUnitPanels;
  end
  else if SameText(AFileName, cMainFile) then
  begin
    Result := cUnitMain;
  end
  else if SameText(AFileName, cMainForm) then
  begin
    Result := cFormMain;
  end
  else if SameText(AFileName, cSharedFile) then
  begin
    Result := cUnitShared;
  end
  else
  begin
    Result := '';
  end;
end;

function Context(const AIndex: ISymbolIndex): TInvertBooleanContext;
begin
  Result := Default(TInvertBooleanContext);
  Result.Index := AIndex;
  Result.Files := [cPanelsFile, cMainFile, cSharedFile];
  Result.Prefix := 'Not';
  Result.IncludeDfm := True;
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := TextOf(AFileName);
      Result := AText <> '';
    end;
end;

/// <summary>Neuer Text je Datei, Name → Text; AWarnings: Hinweise.</summary>
function Run(const AIndex: ISymbolIndex; const AFileName: string; const APosition: TTextPosition;
  const ANewName: string; out AWarnings: TArray<string>): TArray<string>;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mAnswer: TJSONObject;
  mItem: TJSONValue;
  mDocument: TJSONObject;
  mFileName: string;
  mContext: TInvertBooleanContext;
begin
  Result := nil;
  AWarnings := nil;
  mTree := TPascalParser.Parse(TextOf(AFileName));
  mResolver := TNameResolver.Create(AIndex, nil);
  mAnswer := nil;
  try
    mContext := Context(AIndex);
    mContext.NewName := ANewName;
    mAnswer := TInvertBooleanProtocol.Execute(mResolver, mTree, AFileName, TextOf(AFileName), APosition, mContext);
    for mItem in (mAnswer.GetValue('edit') as TJSONObject).GetValue('documentChanges') as TJSONArray do
    begin
      mDocument := TJSONObject(mItem);
      mFileName := TDocumentUris.ToPath((mDocument.GetValue('textDocument') as TJSONObject).GetValue('uri').Value);
      Result := Result + [ExtractFileName(mFileName) + '|' + ApplyDocument(TextOf(mFileName), mDocument)];
    end;
    AWarnings := TJsonRead.Strings(mAnswer, 'warnings');
  finally
    mAnswer.Free;
    mResolver.Free;
    mTree.Free;
  end;
end;

function FileText(const AResults: TArray<string>; const AName: string): string;
var
  mItem: string;
begin
  for mItem in AResults do
  begin
    if SameText(Copy(mItem, 1, Pos('|', mItem) - 1), AName) then
    begin
      Exit(Copy(mItem, Pos('|', mItem) + 1, MaxInt));
    end;
  end;
  Result := '';
end;

{ TInvertBooleanProtocolTests }

procedure TInvertBooleanProtocolTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitPanels, cPanelsFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitMain, cMainFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitShared, cSharedFile, nil));
end;

procedure TInvertBooleanProtocolTests.TearDown;
begin
  FIndex := nil;
end;

procedure TInvertBooleanProtocolTests.PropertyWithFieldSetterAndForm;
var
  mResults, mWarnings: TArray<string>;
  mPanels, mMain, mForm: string;
begin
  mResults := Run(FIndex, cPanelsFile, TTextPosition.Create(12, 14), 'Visible', mWarnings);
  mPanels := FileText(mResults, 'Panels.pas');
  mMain := FileText(mResults, 'Main.pas');
  mForm := FileText(mResults, 'Main.dfm');
  Assert.AreEqual(3, Integer(Length(mResults)), string.Join(#10'----'#10, mResults));
  Assert.Contains(mPanels, '    FVisible: Boolean;'#10'    procedure SetVisible(const Value: Boolean);');
  Assert.Contains(mPanels, '    property Visible: Boolean read FVisible write SetVisible default True;');
  // Das Feld startet mit False; umgekehrt setzt der Konstruktor True.
  Assert.Contains(mPanels, '  inherited Create;'#10'  FVisible := True;'#10'  Ready := True;');
  Assert.Contains(mPanels, 'procedure TFooPanel.SetVisible(const Value: Boolean);'#10'begin'#10 +
    '  if FVisible = Value then'#10'    Exit;'#10'  FVisible := Value;');
  Assert.Contains(mPanels, '    SetVisible(True);');
  Assert.Contains(mMain, '  P.Visible := P.IsEmpty;'#10'  if not P.Visible then');
  Assert.Contains(mForm, '  object Panel1: TFooPanel'#10'    Visible = False');
  Assert.Contains(mForm, '  object Panel2: TBigPanel'#10'    Visible = True');
  Assert.Contains(mForm, '  object Other1: TOther'#10'    Hidden = True');
  Assert.IsTrue(Length(mWarnings) >= 2, string.Join(#10, mWarnings));
  Assert.Contains(string.Join(#10, mWarnings), 'Main.pas, Zeile 14');
  Assert.Contains(string.Join(#10, mWarnings), 'published');
end;

procedure TInvertBooleanProtocolTests.FunctionWithOverride;
var
  mResults, mWarnings: TArray<string>;
  mPanels, mMain: string;
begin
  mResults := Run(FIndex, cPanelsFile, TTextPosition.Create(9, 14), 'HasItems', mWarnings);
  mPanels := FileText(mResults, 'Panels.pas');
  mMain := FileText(mResults, 'Main.pas');
  Assert.Contains(mPanels, '    function HasItems: Boolean; virtual;');
  Assert.Contains(mPanels, '    function HasItems: Boolean; override;');
  Assert.Contains(mPanels, 'function TFooPanel.HasItems: Boolean;'#10'begin'#10'  Result := False;');
  Assert.Contains(mPanels, 'function TBigPanel.HasItems: Boolean;'#10'begin'#10 +
    '  Result := inherited HasItems or Ready;');
  Assert.Contains(mMain, '  P.Hidden := P.HasItems;');
end;

procedure TInvertBooleanProtocolTests.ParameterWithDefault;
var
  mResults, mWarnings: TArray<string>;
  mPanels, mMain: string;
begin
  mResults := Run(FIndex, cPanelsFile, TTextPosition.Create(10, 20), 'ASlow', mWarnings);
  mPanels := FileText(mResults, 'Panels.pas');
  mMain := FileText(mResults, 'Main.pas');
  Assert.Contains(mPanels, '    procedure Show(ASlow: Boolean = True);');
  Assert.Contains(mPanels, 'procedure TFooPanel.Show(ASlow: Boolean);'#10'begin'#10'  if ASlow then');
  Assert.Contains(mMain, '    P.Show(False);'#10'  P.Show;');
end;

procedure TInvertBooleanProtocolTests.GlobalVariableGetsStartValue;
var
  mResults, mWarnings: TArray<string>;
  mPanels, mMain: string;
begin
  mResults := Run(FIndex, cPanelsFile, TTextPosition.Create(19, 3), 'NotReady', mWarnings);
  mPanels := FileText(mResults, 'Panels.pas');
  mMain := FileText(mResults, 'Main.pas');
  Assert.Contains(mPanels, '  NotReady: Boolean = True;');
  Assert.Contains(mPanels, '  NotReady := False;');
  Assert.Contains(mPanels, '  Result := inherited IsEmpty and NotReady;');
  Assert.Contains(mMain, '  if not NotReady then');
end;

procedure TInvertBooleanProtocolTests.AccessorFieldIsRefused;
var
  mWarnings: TArray<string>;
begin
  Assert.WillRaise(
    procedure
    begin
      Run(FIndex, cPanelsFile, TTextPosition.Create(5, 5), 'FVisible', mWarnings);
    end, EJsonRpcError);
  // Prozeduren sind keine Booleans.
  Assert.WillRaise(
    procedure
    begin
      Run(FIndex, cPanelsFile, TTextPosition.Create(10, 15), 'Hide', mWarnings);
    end, EJsonRpcError);
end;

procedure TInvertBooleanProtocolTests.ActionFollowsSetting;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mActions: TArray<TJSONObject>;
  mAction: TJSONObject;
begin
  mTree := TPascalParser.Parse(cUnitPanels);
  mResolver := TNameResolver.Create(FIndex, nil);
  try
    mActions := TInvertBooleanProtocol.Actions(mResolver, mTree, cPanelsFile, 'file:///C:/P/Panels.pas',
      TTextPosition.Create(5, 5), Context(FIndex));
    try
      Assert.AreEqual(1, Integer(Length(mActions)));
      Assert.AreEqual('Bedeutung umkehren (FHidden → FVisible)', mActions[0].GetValue('title').Value);
      Assert.AreEqual(TInvertBooleanProtocol.cClientCommand,
        (mActions[0].GetValue('command') as TJSONObject).GetValue('command').Value);
    finally
      for mAction in mActions do
      begin
        mAction.Free;
      end;
    end;
    Assert.AreEqual(0, Integer(Length(TInvertBooleanProtocol.Actions(mResolver, mTree, cPanelsFile,
      'file:///C:/P/Panels.pas', TTextPosition.Create(10, 15), Context(FIndex)))));
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

procedure TInvertBooleanProtocolTests.ReadsParameterModifiers;
const
  cSignature = 'procedure Toggle(var A, B: Boolean; C: Integer; out D: Boolean; [ref] const E: Boolean)';
begin
  Assert.AreEqual('var', TInvertBooleanProtocol.ParameterModifier(cSignature, 0));
  Assert.AreEqual('var', TInvertBooleanProtocol.ParameterModifier(cSignature, 1));
  Assert.AreEqual('', TInvertBooleanProtocol.ParameterModifier(cSignature, 2));
  Assert.AreEqual('out', TInvertBooleanProtocol.ParameterModifier(cSignature, 3));
  Assert.AreEqual('', TInvertBooleanProtocol.ParameterModifier(cSignature, 4));
  Assert.AreEqual('', TInvertBooleanProtocol.ParameterModifier('procedure Run', 0));
end;

procedure TInvertBooleanProtocolTests.ClassVariableOnlyWarnsWithoutClassConstructor;
var
  mResults, mWarnings: TArray<string>;
  mShared: string;
begin
  mResults := Run(FIndex, cSharedFile, TTextPosition.Create(4, 14), 'Busy', mWarnings);
  mShared := FileText(mResults, 'Shared.pas');
  Assert.Contains(mShared, 'class var Busy: Boolean;');
  Assert.DoesNotContain(mShared, 'Busy := True');
  Assert.Contains(string.Join(#10, mWarnings), 'Shared.pas, Zeile 5');
end;

procedure TInvertBooleanProtocolTests.ClassVariableStartsInClassConstructor;
var
  mResults, mWarnings: TArray<string>;
  mShared: string;
begin
  mResults := Run(FIndex, cSharedFile, TTextPosition.Create(8, 14), 'Awake', mWarnings);
  mShared := FileText(mResults, 'Shared.pas');
  Assert.Contains(mShared, 'class constructor TStarted.Prepare;'#10'begin'#10'  Awake := True;'#10'  Log;'#10'end;');
  Assert.Contains(mShared, 'constructor TStarted.Create;'#10'begin'#10'  inherited Create;'#10'end;');
end;

procedure TInvertBooleanProtocolTests.VariableOfListOnlyWarns;
var
  mResults, mWarnings: TArray<string>;
begin
  mResults := Run(FIndex, cSharedFile, TTextPosition.Create(13, 9), 'Wrong', mWarnings);
  Assert.Contains(FileText(mResults, 'Shared.pas'), '  Left, Wrong: Boolean;');
  Assert.Contains(string.Join(#10, mWarnings), 'Shared.pas, Zeile 14');
  mResults := Run(FIndex, cSharedFile, TTextPosition.Create(13, 3), 'Wrong', mWarnings);
  Assert.Contains(FileText(mResults, 'Shared.pas'), '  Wrong, Right: Boolean;');
  Assert.Contains(string.Join(#10, mWarnings), 'Shared.pas, Zeile 14');
end;

initialization
  TDUnitX.RegisterTestFixture(TInvertBooleanProtocolTests);

end.
