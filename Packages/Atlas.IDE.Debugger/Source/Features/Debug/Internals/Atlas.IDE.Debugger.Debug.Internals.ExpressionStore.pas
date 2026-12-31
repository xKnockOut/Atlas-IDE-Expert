/// <summary>Verlauf von Ausdrücken je Projekt mit seiner Datei.</summary>
/// <remarks>
/// Verbindet TAtlasExpressionHistory (Grenze je Projekt, Reihenfolge, JSON) mit einer Datei des Benutzers
/// (IAtlasDebugUserFile): einmal lesen, nach jeder Änderung schreiben. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ExpressionStore;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Setzt IAtlasExpressionStore um.</summary>
  TAtlasExpressionStore = class(TInterfacedObject, IAtlasExpressionStore)
  private
    FFile: IAtlasDebugUserFile;
    FWhat: string;
    FHistory: IAtlasExpressionHistory;
    FLoaded: Boolean;
    /// <summary>Schreibt den ganzen Verlauf, wenn die Datei geschrieben werden darf.</summary>
    procedure Save;
  public
    /// <summary>Verlauf mit höchstens ALimit Einträgen je Projekt in AFile; AWhat benennt die Datei im Protokoll.
    /// </summary>
    constructor Create(const AFile: IAtlasDebugUserFile; const AWhat: string; ALimit: Integer);
    /// <inheritdoc/>
    procedure Load;
    /// <inheritdoc/>
    function Items(const AProject: string): TArray<string>;
    /// <inheritdoc/>
    procedure Add(const AProject, AExpression: string);
    /// <inheritdoc/>
    procedure Remove(const AProject, AExpression: string);
    /// <inheritdoc/>
    procedure Replace(const AProject: string; const AList: TArray<string>);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.DialogCompletion;

{ TAtlasExpressionStore }

constructor TAtlasExpressionStore.Create(const AFile: IAtlasDebugUserFile; const AWhat: string; ALimit: Integer);
begin
  inherited Create;
  FFile := AFile;
  FWhat := AWhat;
  FHistory := TAtlasExpressionHistory.Create(ALimit);
end;

procedure TAtlasExpressionStore.Load;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  FFile.Load(FWhat,
    function(const AText: string): Boolean
    begin
      Result := FHistory.LoadFromText(AText);
    end);
end;

procedure TAtlasExpressionStore.Save;
begin
  if FFile.Writable then
  begin
    FFile.Save(FWhat, FHistory.ToText);
  end;
end;

function TAtlasExpressionStore.Items(const AProject: string): TArray<string>;
begin
  Result := FHistory.Items(AProject);
end;

procedure TAtlasExpressionStore.Add(const AProject, AExpression: string);
begin
  Load;
  if FHistory.Add(AProject, AExpression) then
  begin
    Save;
  end;
end;

procedure TAtlasExpressionStore.Remove(const AProject, AExpression: string);
begin
  Load;
  if FHistory.Remove(AProject, AExpression) then
  begin
    Save;
  end;
end;

procedure TAtlasExpressionStore.Replace(const AProject: string; const AList: TArray<string>);
var
  mExpression: string;
begin
  Load;
  for mExpression in FHistory.Items(AProject) do
  begin
    FHistory.Remove(AProject, mExpression);
  end;
  // Ältester zuerst hinzufügen: Der jüngste steht danach vorn.
  for mExpression in AList do
  begin
    FHistory.Add(AProject, mExpression);
  end;
  Save;
end;

end.
