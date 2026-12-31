/// <summary>Verlauf des Fensters „Atlas-Doku“ mit Zurück und Vor wie im Browser.</summary>
/// <remarks>
/// Verlauf des Fensters „Atlas-Doku“ (#2430): Zurück und Vor wie im Browser (Maustasten 4/5, Alt+←/→). Eine neue
/// Seite verwirft, was vor der aktuellen lag; dieselbe Seite noch einmal ändert nichts. Höchstens cMaxEntries
/// Einträge, die ältesten fallen weg.</remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.History;

interface

uses
  Atlas.IDE.Help.DocBrowser.Contract,
  Atlas.Text.TestSeam;

type
  TAtlasDocHistory = class
  public const
    cMaxEntries = 100;
  private
    FEntries: TArray<TAtlasDocAddress>;
    FIndex: Integer;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    /// <summary>AAddress besucht (nicht über Zurück bzw. Vor).</summary>
    procedure Visit(const AAddress: TAtlasDocAddress);
    /// <summary>Gibt es eine Seite vor der aktuellen?</summary>
    function CanGoBack: Boolean;
    /// <summary>Gibt es eine Seite hinter der aktuellen (nach Zurück)?</summary>
    function CanGoForward: Boolean;
    /// <summary>Eine Seite zurück; False am Anfang.</summary>
    function GoBack(out AAddress: TAtlasDocAddress): Boolean;
    /// <summary>Eine Seite vor; False am Ende.</summary>
    function GoForward(out AAddress: TAtlasDocAddress): Boolean;
    /// <summary>Aktuelle Seite (für Tests); leer ohne.</summary>
    [TestSeam]
    function Current: TAtlasDocAddress;
    /// <summary>Verwirft alle Einträge (neuer Baum).</summary>
    procedure Clear;
    /// <summary>Anzahl der Einträge, höchstens cMaxEntries (für Tests).</summary>
    [TestSeam]
    function Count: Integer;
  end;

implementation

{ TAtlasDocHistory }

constructor TAtlasDocHistory.Create;
begin
  inherited Create;
  FIndex := -1;
end;

procedure TAtlasDocHistory.Visit(const AAddress: TAtlasDocAddress);
begin
  if AAddress.IsEmpty or ((FIndex >= 0) and FEntries[FIndex].SameAs(AAddress)) then
  begin
    Exit;
  end;
  SetLength(FEntries, FIndex + 2);
  FEntries[FIndex + 1] := AAddress;
  if Length(FEntries) > cMaxEntries then
  begin
    FEntries := Copy(FEntries, Length(FEntries) - cMaxEntries, cMaxEntries);
  end;
  FIndex := High(FEntries);
end;

function TAtlasDocHistory.CanGoBack: Boolean;
begin
  Result := FIndex > 0;
end;

function TAtlasDocHistory.CanGoForward: Boolean;
begin
  Result := FIndex < High(FEntries);
end;

function TAtlasDocHistory.GoBack(out AAddress: TAtlasDocAddress): Boolean;
begin
  AAddress := Default(TAtlasDocAddress);
  Result := CanGoBack;
  if Result then
  begin
    Dec(FIndex);
    AAddress := FEntries[FIndex];
  end;
end;

function TAtlasDocHistory.GoForward(out AAddress: TAtlasDocAddress): Boolean;
begin
  AAddress := Default(TAtlasDocAddress);
  Result := CanGoForward;
  if Result then
  begin
    Inc(FIndex);
    AAddress := FEntries[FIndex];
  end;
end;

function TAtlasDocHistory.Current: TAtlasDocAddress;
begin
  Result := Default(TAtlasDocAddress);
  if FIndex >= 0 then
  begin
    Result := FEntries[FIndex];
  end;
end;

procedure TAtlasDocHistory.Clear;
begin
  FEntries := nil;
  FIndex := -1;
end;

function TAtlasDocHistory.Count: Integer;
begin
  Result := Length(FEntries);
end;

end.
