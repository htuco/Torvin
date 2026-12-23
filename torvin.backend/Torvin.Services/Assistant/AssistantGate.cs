using System.Collections.Concurrent;

namespace Torvin.Services.Assistant;

// U memoriji, jer API radi kao jedna instanca
public sealed class AssistantGate
{
    private readonly ConcurrentDictionary<int, bool> _busy = new();

    public IDisposable? TryEnter(int userId) => _busy.TryAdd(userId, true) ? new Turn(_busy, userId) : null;

    private sealed class Turn(ConcurrentDictionary<int, bool> busy, int userId) : IDisposable
    {
        public void Dispose() => busy.TryRemove(userId, out _);
    }
}
