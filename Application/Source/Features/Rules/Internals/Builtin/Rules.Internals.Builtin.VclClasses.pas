/// <summary>Vorfahrenketten der VCL-Klassen für control-without-parent und sender-cast-mismatch.</summary>
/// <remarks>
/// Vorfahrenketten der Klassen der VCL für die Regeln control-without-parent (#3390) und sender-cast-mismatch (#3401):
/// Die Cloud und die Tests haben keine VCL-Quellen im Index, deshalb steht der Vorfahr bekannter Klassen in einer
/// Tabelle. Aufgenommen sind nur Verknüpfungen, die sicher stimmen; eine Klasse ohne Eintrag bricht die Kette ab und
/// die Regeln schweigen. Klassen aus der Unit und dem Index (eigene Ableitungen) gehen vor.
/// </remarks>
unit Rules.Internals.Builtin.VclClasses;

interface

uses
  System.SysUtils,
  Atlas.Common.Semantics.Ancestry;

type
  TVclClasses = class
  public
    /// <summary>Vorfahr einer VCL-Klasse aus der Tabelle; '' ohne Eintrag.</summary>
    class function ParentOf(const AClassName: string): string; static;
    /// <summary>Klassen von AClassName aufwärts, klein geschrieben, ohne Unit, bis TObject oder TComponent; leer, wenn
    /// die Kette vorher abbricht (Klasse unbekannt). AAncestry kennt die Klassen der Unit und des Index.</summary>
    class function ChainOf(AAncestry: TAncestry; const AClassName: string): TArray<string>; static;
    /// <summary>Hat die Kette die Klasse AClass (ohne Beachtung der Schreibweise)?</summary>
    class function Has(const AChain: TArray<string>; const AClass: string): Boolean; static;
    /// <summary>Name der Klasse in AText (letzter Teil hinter dem Punkt).</summary>
    class function BareName(const AText: string): string; static;
  end;

implementation


const
  cMaxDepth = 32;
  // VCL-Klassen ohne Quelltext im Index: Klasse=Vorfahr, bis TComponent.
  cVclParents: array[0..81] of string = ('TControl=TComponent', 'TWinControl=TControl', 'TGraphicControl=TControl',
    'TCustomControl=TWinControl', 'TScrollingWinControl=TWinControl', 'TScrollBox=TScrollingWinControl',
    'TCustomFrame=TScrollingWinControl', 'TFrame=TCustomFrame', 'TCustomForm=TScrollingWinControl',
    'TForm=TCustomForm', 'TCustomPanel=TCustomControl', 'TPanel=TCustomPanel', 'TCustomGroupBox=TCustomControl',
    'TGroupBox=TCustomGroupBox', 'TCustomRadioGroup=TCustomGroupBox', 'TRadioGroup=TCustomRadioGroup',
    'TCustomListControl=TWinControl', 'TCustomMultiSelectListControl=TCustomListControl',
    'TCustomListBox=TCustomMultiSelectListControl', 'TListBox=TCustomListBox', 'TCheckListBox=TCustomListBox',
    'TCustomCombo=TCustomListControl', 'TCustomComboBox=TCustomCombo', 'TComboBox=TCustomComboBox',
    'TCustomTabControl=TWinControl', 'TTabControl=TCustomTabControl', 'TPageControl=TCustomTabControl',
    'TTabSheet=TWinControl', 'TCustomListView=TWinControl', 'TListView=TCustomListView',
    'TCustomTreeView=TWinControl', 'TTreeView=TCustomTreeView', 'TCustomEdit=TWinControl', 'TEdit=TCustomEdit',
    'TCustomMemo=TCustomEdit', 'TMemo=TCustomMemo', 'TCustomRichEdit=TCustomMemo', 'TRichEdit=TCustomRichEdit',
    'TCustomMaskEdit=TCustomEdit', 'TMaskEdit=TCustomMaskEdit', 'TCustomLabeledEdit=TCustomEdit',
    'TLabeledEdit=TCustomLabeledEdit', 'TButtonControl=TWinControl', 'TCustomButton=TButtonControl',
    'TButton=TCustomButton', 'TCustomCheckBox=TButtonControl', 'TCheckBox=TCustomCheckBox',
    'TRadioButton=TButtonControl', 'TCustomStatusBar=TWinControl', 'TStatusBar=TCustomStatusBar',
    'TToolWindow=TWinControl', 'TToolBar=TToolWindow', 'TTrackBar=TWinControl', 'TProgressBar=TWinControl',
    'TCommonCalendar=TWinControl', 'TDateTimePicker=TCommonCalendar', 'TMonthCalendar=TCommonCalendar',
    'TCustomGrid=TCustomControl', 'TCustomDrawGrid=TCustomGrid', 'TDrawGrid=TCustomDrawGrid',
    'TStringGrid=TDrawGrid', 'TCustomUpDown=TWinControl', 'TUpDown=TCustomUpDown',
    'TCustomLabel=TGraphicControl', 'TLabel=TCustomLabel', 'TImage=TGraphicControl', 'TShape=TGraphicControl',
    'TBevel=TGraphicControl', 'TPaintBox=TGraphicControl', 'TSplitter=TGraphicControl',
    'TSpeedButton=TGraphicControl', 'TToolButton=TGraphicControl', 'TMenu=TComponent', 'TMainMenu=TMenu',
    'TPopupMenu=TMenu', 'TMenuItem=TComponent', 'TTimer=TComponent', 'TApplicationEvents=TComponent',
    'TBasicAction=TComponent', 'TContainedAction=TBasicAction', 'TCustomAction=TContainedAction',
    'TAction=TCustomAction');

class function TVclClasses.ParentOf(const AClassName: string): string;
var
  mEntry: string;
  mSplit: Integer;
begin
  Result := '';
  for mEntry in cVclParents do
  begin
    mSplit := Pos('=', mEntry);
    if SameText(Copy(mEntry, 1, mSplit - 1), AClassName) then
    begin
      Exit(Copy(mEntry, mSplit + 1, MaxInt));
    end;
  end;
end;

class function TVclClasses.BareName(const AText: string): string;
begin
  Result := Copy(AText, LastDelimiter('.', AText) + 1, MaxInt);
end;

class function TVclClasses.ChainOf(AAncestry: TAncestry; const AClassName: string): TArray<string>;
var
  mName, mParent: string;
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
    mParent := AAncestry.ParentOf(mName);
    if mParent = '' then
    begin
      mParent := ParentOf(mName);
    end;
    mName := mParent;
  end;
  Result := nil;
end;

class function TVclClasses.Has(const AChain: TArray<string>; const AClass: string): Boolean;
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

end.
