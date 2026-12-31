/// <summary>Benannte Layouts der Willkommensseite und der Vertrag, der sie liest, schreibt und ändert.</summary>
/// <remarks>
/// Benannte Layouts der Seite (#767): Was die Shell vom Feature braucht, ohne dessen Logik selbst einzubinden.
/// Umgesetzt in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Layouts;

interface

uses
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Benannte Layouts der Seite mit dem aktiven.</summary>
  TAtlasWelcomeLayouts = record
  public
    Items: TArray<TAtlasWelcomeLayout>;
    /// <summary>Index des aktiven Layouts in Items.</summary>
    Active: Integer;
    /// <summary>Ein Layout „Standard“ mit den Plätzen von Atlas.</summary>
    class function Defaults: TAtlasWelcomeLayouts; static;
    /// <summary>Stelle des Layouts AName (getrimmt, Groß/klein egal); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Namen aller Layouts in ihrer Reihenfolge.</summary>
    function Names: TArray<string>;
    /// <summary>Aktives Layout; ohne gültiges das erste, ohne Layouts das Atlas-Layout.</summary>
    function Current: TAtlasWelcomeLayout;
    /// <summary>Name des aktiven Layouts.</summary>
    function ActiveName: string;
    /// <summary>Das aktive Layout ersetzt (Name bleibt).</summary>
    function WithCurrent(const ALayout: TAtlasWelcomeLayout): TAtlasWelcomeLayouts;
    /// <summary>AName aktivieren; False, wenn es das Layout nicht gibt.</summary>
    function Activated(const AName: string; out ALayouts: TAtlasWelcomeLayouts): Boolean;
    /// <summary>Kopie des aktiven Layouts unter AName, danach aktiv; False bei leerem oder vergebenem Namen.
    /// </summary>
    function Added(const AName: string; out ALayouts: TAtlasWelcomeLayouts): Boolean;
    /// <summary>Aktives Layout umbenennen; False bei leerem oder vergebenem Namen.</summary>
    function Renamed(const AName: string; out ALayouts: TAtlasWelcomeLayouts): Boolean;
    /// <summary>Aktives Layout löschen, danach ist das vorige aktiv; False beim letzten Layout.</summary>
    function Deleted(out ALayouts: TAtlasWelcomeLayouts): Boolean;
    /// <summary>ABase, sonst „ABase 2“, „ABase 3“ …, der noch frei ist.</summary>
    function UniqueName(const ABase: string): string;
    /// <summary>Taugt AName als Layoutname (nicht leer)?</summary>
    class function ValidName(const AName: string): Boolean; static;
  end;

  /// <summary>Layouts lesen, schreiben und ändern.</summary>
  IAtlasWelcomeLayoutRules = interface
    ['{D78B94A8-4664-5F9B-A3C2-E09BF5638506}']
    /// <summary>Liste aus welcomePage.layouts und welcomePage.activeLayout; '' oder ungültig = Vorgabe,
    /// unbekannter Name = erstes Layout.</summary>
    function FromJson(const AText, AActive: string): TAtlasWelcomeLayouts;
    /// <summary>JSON-Liste; '' für die Vorgabe.</summary>
    function ToJson(const ALayouts: TAtlasWelcomeLayouts): string;
    /// <summary>ALayout mit AId ganz oben in der ersten Spalte.</summary>
    function MovedToTop(const ALayout: TAtlasWelcomeLayout; const AId: string): TAtlasWelcomeLayout;
    /// <summary>ALayout mit gesetzter Sichtbarkeit von AId.</summary>
    function WithVisible(const ALayout: TAtlasWelcomeLayout; const AId: string; AVisible: Boolean): TAtlasWelcomeLayout;
    /// <summary>ALayout mit den Bereichen aus AIds, die es noch nicht kennt, am Ende der Spalte mit dem meisten Platz
    /// (AWeight je Bereich; nil = jeder Platz zählt 1). AAdded nennt die neuen Kennungen.</summary>
    function Adopted(const ALayout: TAtlasWelcomeLayout; const AIds: TArray<string>;
      const AWeight: TAtlasWelcomeWeight; out AAdded: TArray<string>): TAtlasWelcomeLayout;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasWelcomeLayouts }

class function TAtlasWelcomeLayouts.Defaults: TAtlasWelcomeLayouts;
begin
  Result.Items := [TAtlasWelcomeLayout.Atlas];
  Result.Active := 0;
end;

function TAtlasWelcomeLayouts.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Items) do
  begin
    if SameText(Items[mIndex].Name, Trim(AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasWelcomeLayouts.Names: TArray<string>;
var
  mLayout: TAtlasWelcomeLayout;
begin
  Result := nil;
  for mLayout in Items do
  begin
    Result := Result + [mLayout.Name];
  end;
end;

function TAtlasWelcomeLayouts.Current: TAtlasWelcomeLayout;
begin
  if (Active >= 0) and (Active <= High(Items)) then
  begin
    Result := Items[Active];
  end
  else if Length(Items) > 0 then
  begin
    Result := Items[0];
  end
  else
  begin
    Result := TAtlasWelcomeLayout.Atlas;
  end;
end;

function TAtlasWelcomeLayouts.ActiveName: string;
begin
  Result := Current.Name;
end;

function TAtlasWelcomeLayouts.WithCurrent(const ALayout: TAtlasWelcomeLayout): TAtlasWelcomeLayouts;
begin
  Result := Self;
  Result.Items := Copy(Items);
  if Length(Result.Items) = 0 then
  begin
    Result.Items := [ALayout];
    Result.Active := 0;
    Exit;
  end;
  if (Result.Active < 0) or (Result.Active > High(Result.Items)) then
  begin
    Result.Active := 0;
  end;
  Result.Items[Result.Active] := ALayout;
  Result.Items[Result.Active].Name := Items[Result.Active].Name;
end;

function TAtlasWelcomeLayouts.Activated(const AName: string; out ALayouts: TAtlasWelcomeLayouts): Boolean;
var
  mIndex: Integer;
begin
  ALayouts := Self;
  mIndex := IndexOf(AName);
  Result := mIndex >= 0;
  if Result then
  begin
    ALayouts.Active := mIndex;
  end;
end;

function TAtlasWelcomeLayouts.Added(const AName: string; out ALayouts: TAtlasWelcomeLayouts): Boolean;
var
  mLayout: TAtlasWelcomeLayout;
begin
  ALayouts := Self;
  Result := ValidName(AName) and (IndexOf(AName) < 0);
  if not Result then
  begin
    Exit;
  end;
  mLayout := Current;
  mLayout.Name := Trim(AName);
  mLayout.Slots := Copy(mLayout.Slots);
  ALayouts.Items := Copy(Items) + [mLayout];
  ALayouts.Active := High(ALayouts.Items);
end;

function TAtlasWelcomeLayouts.Renamed(const AName: string; out ALayouts: TAtlasWelcomeLayouts): Boolean;
var
  mOther: Integer;
begin
  ALayouts := Self;
  mOther := IndexOf(AName);
  Result := ValidName(AName) and ((mOther < 0) or (mOther = Active)) and (Active >= 0) and (Active <= High(Items));
  if not Result then
  begin
    Exit;
  end;
  ALayouts.Items := Copy(Items);
  ALayouts.Items[Active].Name := Trim(AName);
end;

function TAtlasWelcomeLayouts.Deleted(out ALayouts: TAtlasWelcomeLayouts): Boolean;
begin
  ALayouts := Self;
  Result := (Length(Items) > 1) and (Active >= 0) and (Active <= High(Items));
  if not Result then
  begin
    Exit;
  end;
  ALayouts.Items := Copy(Items);
  Delete(ALayouts.Items, Active, 1);
  ALayouts.Active := Active - 1;
  if ALayouts.Active < 0 then
  begin
    ALayouts.Active := 0;
  end;
end;

function TAtlasWelcomeLayouts.UniqueName(const ABase: string): string;
var
  mNumber: Integer;
begin
  Result := Trim(ABase);
  mNumber := 1;
  while IndexOf(Result) >= 0 do
  begin
    Inc(mNumber);
    Result := Trim(ABase) + ' ' + IntToStr(mNumber);
  end;
end;

class function TAtlasWelcomeLayouts.ValidName(const AName: string): Boolean;
begin
  Result := Trim(AName) <> '';
end;

end.
