static __thread int counter = 17;

__declspec(dllexport) int next_value(void)
{
    return counter++;
}
