unit Rules.Builtin.WindowControls;

// Wissen der Regel control-without-parent (#3390) über fensterpflichtige Mitglieder von VCL-Steuerelementen:
// - Vorfahrenkette einer Klasse aus Datei und Index, bei VCL-Klassen ohne Quelltext aus einer festen Tabelle
//   (TListBox → TCustomListBox → TWinControl …); eine abgebrochene Kette heißt "unbekannt", dann schweigt die Regel.
// - Die Mitglieder, die ein Fenster brauchen (Option needsWindow): "Klasse.Mitglied" oder "Klasse.Mitglied:Art" mit
//   den Arten write (Zuweisung oder verändernder Aufruf), virtual (Style := lbVirtual*), tab (Reiter ohne Fenster
//   des Seitenreiters) und ownerdata (Items.Count bei OwnerData). Ohne Art zählt jeder Zugriff.
// - Zugriffsketten Steuerelement.Mitglied.Teil, aus dem Syntaxbaum gelesen (TAccessChain).

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry;

type
  {$SCOPEDENUMS ON}
  TWindowAccess = (Any, Write, VirtualStyle, VisibleTab, OwnerData);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Mitglied, das ein Fenster braucht: Klasse (oder Vorfahr), Name, Art des Zugriffs.</summary>
  TWindowNeed = record
    OwnerClass: string;
    Member: string;
    Access: TWindowAccess;
  end;

  /// <summary>Zugriff auf ein Steuerelement im Quelltext: Mitglieder hinter dem Steuerelement (Items, Add), der
  /// Knoten des ersten Mitglieds (für die Fundstelle) und der äußerste Knoten der Kette.</summary>
  TAccessChain = record
    Names: TArray<string>;
    Member: TSyntaxNode;
    Top: TSyntaxNode;
    /// <summary>Die Kette ist das Ziel einer Zuweisung (Items := …, Items[0] := …, Items.Text := …).</summary>
    Written: Boolean;
    /// <summary>AReceiver ist der Bezeichner des Steuerelements; ABare: der Bezeichner ist selbst das Mitglied
    /// (Handle im eigenen Konstruktor, ohne Steuerelement davor).</summary>
    class function Of_(AReceiver: TSyntaxNode; ABare: Boolean): TAccessChain; static;
  end;

  /// <summary>Fundstelle: ein Zugriff, der ein Fenster braucht, an einem Steuerelement ohne Fenster.</summary>
  TWindowHit = record
    Range: TTextRange;
    /// <summary>Klasse und Mitglied, z. B. TListBox.Items.</summary>
    Member: string;
    /// <summary>Das Steuerelement (Result, mListe) bzw. beim Konstruktor die Klasse, die noch kein Fenster hat.</summary>
    Receiver: string;
    /// <summary>Im Konstruktor eines Steuerelements, dessen Parent erst nach dem Anlegen kommt.</summary>
    InConstructor: Boolean;
  end;

  TWindowControls = class
  private
    FAncestry: TAncestry;
    FNeeds: TArray<TWindowNeed>;
    function ParentName(const AName: string): string;
    function MatchesNeed(const ANeed: TWindowNeed; const AChain: TArray<string>;
      const AAccess: TAccessChain; AOwnerData: Boolean): Boolean;
  public
    constructor Create(AAncestry: TAncestry; const ANeeds: TArray<TWindowNeed>);
    /// <summary>Klassen von AClassName aufwärts, klein geschrieben, ohne Unit; leer, wenn die Kette weder TObject noch
    /// eine bekannte VCL-Klasse erreicht.</summary>
    function ChainOf(const AClassName: string): TArray<string>;
    /// <summary>Hat die Kette TWinControl, aber kein Formular (Formulare haben kein WS_CHILD)?</summary>
    class function IsChildControl(const AChain: TArray<string>): Boolean; static;
    /// <summary>Hat die Kette die Klasse AClass (ohne Beachtung der Schreibweise)?</summary>
    class function Has(const AChain: TArray<string>; const AClass: string): Boolean; static;
    /// <summary>Braucht der Zugriff AAccess auf ein Steuerelement mit der Kette AChain ein Fenster? AMember: sein
    /// Name; AOwnerData: OwnerData ist gesetzt (bei Listen).</summary>
    function Needs(const AChain: TArray<string>; const AAccess: TAccessChain; AOwnerData: Boolean;
      out AMember: string): Boolean;
    /// <summary>Gibt es einen Eintrag der Art VisibleTab für das Mitglied AMember?</summary>
    function HasTabNeed(const AMember: string): Boolean;
    /// <summary>Einträge aus den Texten der Option needsWindow; ungültige entfallen.</summary>
    class function Parse(const AEntries: TArray<string>): TArray<TWindowNeed>; static;
    /// <summary>Die Einträge ohne Option: nachweislich fensterpflichtige Mitglieder.</summary>
    class function Defaults: TArray<string>; static;
    /// <summary>Name der Klasse in AText (letzter Teil hinter dem Punkt).</summary>
    class function BareName(const AText: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxNodes;

const
  cMaxDepth = 32;
  cDefaultNeeds: array[0..10] of string = ('TWinControl.Handle', 'TWinControl.HandleNeeded', 'TWinControl.SetFocus',
    'TCustomListBox.Items:write', 'TCustomListBox.Style:virtual', 'TTabControl.Tabs:write',
    'TPageControl.ActivePage:write', 'TTabSheet.PageControl:tab', 'TScrollBox.ClientWidth',
    'TScrollBox.ClientHeight', 'TCustomListView.Items:ownerdata');
  // Namen der Arten hinter dem Doppelpunkt, in der Reihenfolge von TWindowAccess ab Write.
  cAccessNames: array[0..3] of string = ('write', 'virtual', 'tab', 'ownerdata');
  // Aufrufe an einer Liste von Texten, die sie verändern (und so ein Fenster brauchen).
  cMutatingCalls: array[0..14] of string = ('Add', 'AddObject', 'AddPair', 'AddStrings', 'Append', 'Assign', 'Clear',
    'Delete', 'Exchange', 'Insert', 'InsertObject', 'LoadFromFile', 'LoadFromStream', 'Move', 'Sort');
  // VCL-Klassen ohne Quelltext im Index: Klasse=Vorfahr, bis TComponent.
  cVclParents: array[0..47] of string = ('TControl=TComponent', 'TWinControl=TControl', 'TGraphicControl=TControl',
    'TCustomControl=TWinControl', 'TScrollingWinControl=TWinControl', 'TScrollBox=TScrollingWinControl',
    'TCustomFrame=TScrollingWinControl', 'TFrame=TCustomFrame', 'TCustomForm=TScrollingWinControl',
    'TForm=TCustomForm', 'TCustomPanel=TCustomControl', 'TPanel=TCustomPanel', 'TCustomGroupBox=TCustomControl',
    'TGroupBox=TCustomGroupBox', 'TCustomListBox=TWinControl', 'TListBox=TCustomListBox',
    'TCheckListBox=TCustomListBox', 'TCustomComboBox=TWinControl', 'TComboBox=TCustomComboBox',
    'TCustomTabControl=TWinControl', 'TTabControl=TCustomTabControl', 'TPageControl=TCustomTabControl',
    'TTabSheet=TWinControl', 'TCustomListView=TWinControl', 'TListView=TCustomListView',
    'TCustomTreeView=TWinControl', 'TTreeView=TCustomTreeView', 'TCustomEdit=TWinControl', 'TEdit=TCustomEdit',
    'TCustomMemo=TCustomEdit', 'TMemo=TCustomMemo', 'TCustomRichEdit=TCustomMemo', 'TRichEdit=TCustomRichEdit',
    'TButtonControl=TWinControl', 'TButton=TButtonControl', 'TCheckBox=TButtonControl',
    'TRadioButton=TButtonControl', 'TCustomStatusBar=TWinControl', 'TStatusBar=TCustomStatusBar',
    'TToolBar=TWinControl', 'TTrackBar=TWinControl', 'TProgressBar=TWinControl', 'TCustomGrid=TCustomControl',
    'TCustomDrawGrid=TCustomGrid', 'TDrawGrid=TCustomDrawGrid', 'TStringGrid=TDrawGrid', 'TCustomUpDown=TWinControl',
    'TLabeledEdit=TCustomEdit');

/// <summary>Vorfahr einer VCL-Klasse aus der Tabelle; '' ohne Eintrag.</summary>
function VclParent(const AName: string): string;
var
  mEntry: string;
  mSplit: Integer;
begin
  Result := '';
  for mEntry in cVclParents do
  begin
    mSplit := Pos('=', mEntry);
    if SameText(Copy(mEntry, 1, mSplit - 1), AName) then
    begin
      Exit(Copy(mEntry, mSplit + 1, MaxInt));
    end;
  end;
end;

{ TAccessChain }

class function TAccessChain.Of_(AReceiver: TSyntaxNode; ABare: Boolean): TAccessChain;
var
  mCurrent, mParent: TSyntaxNode;
begin
  Result := Default(TAccessChain);
  mCurrent := AReceiver;
  if ABare then
  begin
    Result.Names := [AReceiver.Name];
    Result.Member := AReceiver;
  end;
  mParent := mCurrent.Parent;
  while mParent <> nil do
  begin
    if (mParent.Kind = TSyntaxKind.MemberAccess) and (mParent.ChildCount > 0) and (mParent[0] = mCurrent) then
    begin
      Result.Names := Result.Names + [mParent.Name];
      if Result.Member = nil then
      begin
        Result.Member := mParent;
      end;
    end
    else if not ((mParent.Kind in [TSyntaxKind.Call, TSyntaxKind.IndexAccess]) and (mParent[0] = mCurrent)) then
    begin
      Break;
    end;
    mCurrent := mParent;
    mParent := mCurrent.Parent;
  end;
  Result.Top := mCurrent;
  Result.Written := (mCurrent.Parent <> nil) and (mCurrent.Parent.Kind = TSyntaxKind.AssignStatement) and
    (mCurrent.Parent[0] = mCurrent);
end;

{ TWindowControls }

constructor TWindowControls.Create(AAncestry: TAncestry; const ANeeds: TArray<TWindowNeed>);
begin
  inherited Create;
  FAncestry := AAncestry;
  FNeeds := ANeeds;
end;

class function TWindowControls.BareName(const AText: string): string;
begin
  Result := Copy(AText, LastDelimiter('.', AText) + 1, MaxInt);
end;

/// <summary>Vorfahr von AName aus Datei und Index, sonst aus der VCL-Tabelle; '' ohne Angabe.</summary>
function TWindowControls.ParentName(const AName: string): string;
begin
  Result := FAncestry.ParentOf(AName);
  if Result = '' then
  begin
    Result := VclParent(AName);
  end;
end;

function TWindowControls.ChainOf(const AClassName: string): TArray<string>;
var
  mName: string;
  mDepth: Integer;
begin
  Result := nil;
  mName := BareName(AClassName);
  for mDepth := 1 to cMaxDepth do
  begin
    if mName = '' then
    begin
      Exit(nil);
    end;
    Result := Result + [LowerCase(mName)];
    if SameText(mName, 'TObject') or SameText(mName, 'TComponent') then
    begin
      Exit;
    end;
    mName := ParentName(mName);
  end;
  Result := nil;
end;

class function TWindowControls.Has(const AChain: TArray<string>; const AClass: string): Boolean;
var
  mName: string;
begin
  for mName in AChain do
  begin
    if SameText(mName, AClass) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TWindowControls.IsChildControl(const AChain: TArray<string>): Boolean;
begin
  Result := Has(AChain, 'TWinControl') and not Has(AChain, 'TCustomForm');
end;

/// <summary>Ist AValue der Wert lbVirtual oder lbVirtualOwnerDraw (auch mit TListBoxStyle davor)?</summary>
function IsVirtualStyle(AValue: TSyntaxNode): Boolean;
var
  mName: string;
begin
  mName := TSyntaxNodes.DottedName(TSyntaxNodes.Unparen(AValue));
  mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  Result := StartsText('lbVirtual', mName);
end;

function TWindowControls.MatchesNeed(const ANeed: TWindowNeed; const AChain: TArray<string>;
  const AAccess: TAccessChain; AOwnerData: Boolean): Boolean;
begin
  Result := False;
  if (Length(AAccess.Names) = 0) or not Has(AChain, ANeed.OwnerClass) or
    not SameText(AAccess.Names[0], ANeed.Member) then
  begin
    Exit;
  end;
  case ANeed.Access of
    TWindowAccess.Any:
      Result := True;
    TWindowAccess.Write:
      Result := AAccess.Written or ((Length(AAccess.Names) > 1) and MatchText(AAccess.Names[1], cMutatingCalls));
    TWindowAccess.VirtualStyle:
      Result := AAccess.Written and (Length(AAccess.Names) = 1) and (AAccess.Top.Parent.ChildCount > 1) and
        IsVirtualStyle(AAccess.Top.Parent[1]);
    TWindowAccess.OwnerData:
      Result := AOwnerData and (Length(AAccess.Names) > 1) and SameText(AAccess.Names[1], 'Count');
  end;
end;

function TWindowControls.Needs(const AChain: TArray<string>; const AAccess: TAccessChain; AOwnerData: Boolean;
  out AMember: string): Boolean;
var
  mNeed: TWindowNeed;
begin
  AMember := '';
  for mNeed in FNeeds do
  begin
    if MatchesNeed(mNeed, AChain, AAccess, AOwnerData) then
    begin
      AMember := AAccess.Names[0];
      Exit(True);
    end;
  end;
  Result := False;
end;

function TWindowControls.HasTabNeed(const AMember: string): Boolean;
var
  mNeed: TWindowNeed;
begin
  for mNeed in FNeeds do
  begin
    if (mNeed.Access = TWindowAccess.VisibleTab) and SameText(mNeed.Member, AMember) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TWindowControls.Defaults: TArray<string>;
var
  mEntry: string;
begin
  Result := nil;
  for mEntry in cDefaultNeeds do
  begin
    Result := Result + [mEntry];
  end;
end;

/// <summary>Eintrag "Klasse.Mitglied[:Art]" als TWindowNeed; False bei ungültigem Eintrag.</summary>
function TryParseNeed(const AEntry: string; out ANeed: TWindowNeed): Boolean;
var
  mColon, mDot, mKind: Integer;
  mName: string;
begin
  ANeed := Default(TWindowNeed);
  mName := Trim(AEntry);
  mColon := Pos(':', mName);
  ANeed.Access := TWindowAccess.Any;
  if mColon > 0 then
  begin
    mKind := IndexText(Trim(Copy(mName, mColon + 1, MaxInt)), cAccessNames);
    if mKind < 0 then
    begin
      Exit(False);
    end;
    ANeed.Access := TWindowAccess(Ord(TWindowAccess.Write) + mKind);
    mName := Trim(Copy(mName, 1, mColon - 1));
  end;
  mDot := LastDelimiter('.', mName);
  ANeed.OwnerClass := Copy(mName, 1, mDot - 1);
  ANeed.Member := Copy(mName, mDot + 1, MaxInt);
  Result := (mDot > 1) and (ANeed.Member <> '');
end;

class function TWindowControls.Parse(const AEntries: TArray<string>): TArray<TWindowNeed>;
var
  mEntry: string;
  mNeed: TWindowNeed;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if TryParseNeed(mEntry, mNeed) then
    begin
      Result := Result + [mNeed];
    end;
  end;
end;

end.
