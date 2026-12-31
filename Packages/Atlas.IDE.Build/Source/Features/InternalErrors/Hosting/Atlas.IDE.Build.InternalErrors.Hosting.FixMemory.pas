/// <summary>Gedächtnis der Hilfe bei internen Compilerfehlern: zuletzt hilfreicher und ausstehender Schritt je
/// Projekt.</summary>
/// <remarks>
/// Gedächtnis der Hilfe bei internen Compilerfehlern (#566), ohne VCL und Open Tools API: je Projekt der Schritt, der
/// zuletzt geholfen hat (er steht beim nächsten Mal oben), und der Schritt, den der Benutzer gerade gewählt hat und
/// dessen Erfolg noch aussteht (er überlebt den Neustart der IDE). Als Text mit einer Zeile je Eintrag:
/// "last&lt;TAB&gt;Projekt&lt;TAB&gt;Schritt" bzw. "pending&lt;TAB&gt;Projekt&lt;TAB&gt;Schritt". Das Projekt ist der
/// Schlüssel des .dproj-Pfads aus TPathKeys.KeyOf (groß geschrieben). Gelesen und geschrieben wird der Text; wo er
/// liegt, entscheidet der Aufrufer.
/// </remarks>
unit Atlas.IDE.Build.InternalErrors.Hosting.FixMemory;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract.InternalError;

type
  TAtlasInternalFixMemory = class
  private
    FLast: TDictionary<string, TAtlasFixStep>;
    FPending: TDictionary<string, TAtlasFixStep>;
    /// <summary>Schlüssel des Projekts AProject aus TPathKeys.KeyOf (groß geschrieben).</summary>
    class function KeyOf(const AProject: string): string; static;
    /// <summary>Eine Zeile des gespeicherten Texts lesen; ungültige Zeilen fallen weg.</summary>
    procedure AddLine(const ALine: string);
  public
    /// <summary>Leeres Gedächtnis.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ersetzt den Inhalt durch den gespeicherten Text; unlesbare Zeilen werden übergangen.</summary>
    procedure Load(const AText: string);
    /// <summary>Der Inhalt als Text zum Speichern; nach Projekt und Art sortiert, damit der Text stabil ist.</summary>
    function Text: string;
    /// <summary>Der Schritt, der bei AProject zuletzt geholfen hat.</summary>
    function Last(const AProject: string; out AStep: TAtlasFixStep): Boolean;
    /// <summary>Der gewählte Schritt, dessen Erfolg bei AProject aussteht.</summary>
    function Pending(const AProject: string; out AStep: TAtlasFixStep): Boolean;
    /// <summary>AStep ist gewählt; sein Erfolg steht aus.</summary>
    procedure Choose(const AProject: string; AStep: TAtlasFixStep);
    /// <summary>Der gewählte Schritt hat nicht geholfen.</summary>
    procedure Failed(const AProject: string);
    /// <summary>Der gewählte Schritt hat geholfen: Er wird zum zuletzt erfolgreichen. False, wenn keiner aussteht.
    /// </summary>
    function Helped(const AProject: string; out AStep: TAtlasFixStep): Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.InternalError;

const
  cLast = 'last';
  cPending = 'pending';
  cTab = #9;

{ TAtlasInternalFixMemory }

constructor TAtlasInternalFixMemory.Create;
begin
  inherited Create;
  FLast := TDictionary<string, TAtlasFixStep>.Create;
  FPending := TDictionary<string, TAtlasFixStep>.Create;
end;

destructor TAtlasInternalFixMemory.Destroy;
begin
  FPending.Free;
  FLast.Free;
  inherited Destroy;
end;

class function TAtlasInternalFixMemory.KeyOf(const AProject: string): string;
begin
  Result := TPathKeys.KeyOf(AProject);
end;

procedure TAtlasInternalFixMemory.AddLine(const ALine: string);
var
  mFirst, mSecond: Integer;
  mKind, mProject: string;
  mStep: TAtlasFixStep;
begin
  mFirst := Pos(cTab, ALine);
  if mFirst < 2 then
  begin
    Exit;
  end;
  mSecond := Pos(cTab, Copy(ALine, mFirst + 1, Length(ALine)));
  if mSecond < 2 then
  begin
    Exit;
  end;
  mSecond := mFirst + mSecond;
  mKind := Copy(ALine, 1, mFirst - 1);
  // Ältere Dateien nennen das Projekt klein geschrieben.
  mProject := KeyOf(Copy(ALine, mFirst + 1, mSecond - mFirst - 1));
  if (mProject = '') or not TAtlasInternalErrors.TryStep(Trim(Copy(ALine, mSecond + 1, Length(ALine))), mStep) then
  begin
    Exit;
  end;
  if SameText(mKind, cLast) then
  begin
    FLast.AddOrSetValue(mProject, mStep);
  end
  else if SameText(mKind, cPending) then
  begin
    FPending.AddOrSetValue(mProject, mStep);
  end;
end;

procedure TAtlasInternalFixMemory.Load(const AText: string);
var
  mText, mLine: string;
  mEnd: Integer;
begin
  FLast.Clear;
  FPending.Clear;
  mText := StringReplace(AText, #13, '', [rfReplaceAll]);
  while mText <> '' do
  begin
    mEnd := Pos(#10, mText);
    if mEnd = 0 then
    begin
      mLine := mText;
      mText := '';
    end
    else
    begin
      mLine := Copy(mText, 1, mEnd - 1);
      mText := Copy(mText, mEnd + 1, Length(mText));
    end;
    AddLine(mLine);
  end;
end;

function TAtlasInternalFixMemory.Text: string;
var
  mLines: TList<string>;
  mPair: TPair<string, TAtlasFixStep>;
  mLine: string;
begin
  mLines := TList<string>.Create;
  try
    for mPair in FLast do
    begin
      mLines.Add(cLast + cTab + mPair.Key + cTab + TAtlasInternalErrors.StepKey(mPair.Value));
    end;
    for mPair in FPending do
    begin
      mLines.Add(cPending + cTab + mPair.Key + cTab + TAtlasInternalErrors.StepKey(mPair.Value));
    end;
    mLines.Sort;
    Result := '';
    for mLine in mLines do
    begin
      Result := Result + mLine + #10;
    end;
  finally
    mLines.Free;
  end;
end;

function TAtlasInternalFixMemory.Last(const AProject: string; out AStep: TAtlasFixStep): Boolean;
var
  mFound: TAtlasFixStep;
begin
  Result := FLast.TryGetValue(KeyOf(AProject), mFound);
  AStep := TAtlasFixStep.DeleteDcus;
  if Result then
  begin
    AStep := mFound;
  end;
end;

function TAtlasInternalFixMemory.Pending(const AProject: string; out AStep: TAtlasFixStep): Boolean;
var
  mFound: TAtlasFixStep;
begin
  Result := FPending.TryGetValue(KeyOf(AProject), mFound);
  AStep := TAtlasFixStep.DeleteDcus;
  if Result then
  begin
    AStep := mFound;
  end;
end;

procedure TAtlasInternalFixMemory.Choose(const AProject: string; AStep: TAtlasFixStep);
begin
  FPending.AddOrSetValue(KeyOf(AProject), AStep);
end;

procedure TAtlasInternalFixMemory.Failed(const AProject: string);
begin
  FPending.Remove(KeyOf(AProject));
end;

function TAtlasInternalFixMemory.Helped(const AProject: string; out AStep: TAtlasFixStep): Boolean;
begin
  Result := Pending(AProject, AStep);
  if Result then
  begin
    FLast.AddOrSetValue(KeyOf(AProject), AStep);
    FPending.Remove(KeyOf(AProject));
  end;
end;

end.
